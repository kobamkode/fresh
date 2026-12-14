#!/usr/bin/env bash
set -euo pipefail

# Sections: all|packages|dotfiles|tools|agents. Each reruns on its own, but
# assumes the earlier ones ran here once — tools before agents, because agents
# need mise's node. `all` is a new machine minus agents: those stay a separate
# step.

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# mise shims and ~/.local/bin carry what the sections below install.
export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$HOME/go/bin:$PATH"

packages() {
    sudo -v
    # An upgrade can outlast sudo's 5-minute window; refresh the timestamp so an
    # unattended run does not stall at a password prompt.
    (
        while sudo -n true 2>/dev/null; do sleep 60; done
    ) &
    sudo_keepalive=$!
    trap 'kill "$sudo_keepalive" 2>/dev/null || true' EXIT

    echo "==> enabling copr repos"
    sudo dnf copr enable -y scottames/ghostty
    sudo dnf copr enable -y komapro/nerd-fonts

    echo "==> upgrading system"
    sudo dnf upgrade -y

    echo "==> installing packages"
    sudo dnf group install -y development-tools
    sudo dnf install -y \
        git gh neovim tmux ripgrep fd-find fzf bash-completion ghostty zoxide stow glances tealdeer
    sudo dnf install -y jetbrainsmono-nerd-font
    fc-cache -f
    DBEAVER_URL=https://dbeaver.io/files/dbeaver-ce-latest-linux-x86_64.rpm
    dbeaver_latest=$(curl -fsSI "$DBEAVER_URL" \
        | sed -n 's#^[Ll]ocation:.*/dbeaver-ce-\([0-9][^/]*\)-linux.*#\1#p' | tr -d '\r')
    dbeaver_current=$(rpm -q --qf '%{VERSION}' dbeaver-ce 2>/dev/null || true)
    if [ "$dbeaver_latest" != "$dbeaver_current" ]; then
        sudo dnf install -y "$DBEAVER_URL"
    fi

    echo "==> docker"
    [ -f /etc/yum.repos.d/docker-ce.repo ] || \
        sudo dnf config-manager addrepo --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo
    sudo dnf install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    sudo systemctl enable --now docker
    sudo usermod -aG docker "$(id -un)"

    echo "==> tailscale"
    # No Fedora package, so its repo is the update path. Only the daemon:
    # `tailscale up` stays interactive.
    [ -f /etc/yum.repos.d/tailscale.repo ] || \
        sudo dnf config-manager addrepo --from-repofile=https://pkgs.tailscale.com/stable/fedora/tailscale.repo
    sudo dnf install -y tailscale
    sudo systemctl enable --now tailscaled

    echo "==> login shell"
    [ "$(basename "$(getent passwd "$(id -un)" | cut -d: -f7)")" = bash ] || \
        sudo chsh -s "$(command -v bash)" "$(id -un)"

    echo "==> flatpak"
    sudo flatpak remote-add --if-not-exists flathub \
        https://flathub.org/repo/flathub.flatpakrepo
    flatpak install -y --noninteractive --or-update flathub io.github.CyberTimon.RapidRAW md.obsidian.Obsidian
}

dotfiles() {
    echo "==> git identity"
    git config --global user.name >/dev/null || git config --global user.name "Mario Wibisono"
    git config --global user.email >/dev/null || git config --global user.email "kobamkode@gmail.com"

    echo "==> stow dotfiles"
    while IFS= read -r rel; do
        case $rel in
        config/*) target="$HOME/.config/${rel#config/}" ;;
        bash/*) target="$HOME/${rel#bash/}" ;;
        pi/*) target="$HOME/${rel#pi/}" ;;
        esac
        rm -f "$target"
    done < <(git -C "$DOTFILES_DIR" ls-files config bash pi)
    stow --no-folding -d "$DOTFILES_DIR" -t "$HOME/.config" config
    stow --no-folding -d "$DOTFILES_DIR" -t "$HOME" bash
    stow --no-folding -d "$DOTFILES_DIR" -t "$HOME" pi

    rm -f "$HOME/.pi/agent/settings.json"
    install -m 644 "$DOTFILES_DIR/pi/.pi/agent/settings.json" "$HOME/.pi/agent/settings.json"

    echo "==> neovim config"
    if [ -d "$HOME/.config/nvim/.git" ]; then
        git -C "$HOME/.config/nvim" pull --rebase --autostash || {
            echo "warning: nvim config diverged, skipped update" >&2
            git -C "$HOME/.config/nvim" rebase --abort 2>/dev/null || true
        }
    elif [ ! -d "$HOME/.config/nvim" ]; then
        git clone https://github.com/kobamkode/kickstart.nvim.git "$HOME/.config/nvim"
    fi
    echo "==> installing neovim plugins"
    nvim --headless '+qa'
}

tools() {
    echo "==> dev tools (mise)"
    curl -fsSL https://mise.run | sh
    # node pinned at 26 (summarize needs >=24); the rest float.
    mise use --global node@26 go hugo-extended bun rust starship@latest lazygit lazydocker
    # npm: tools, not `npm install -g`: a global install lives inside the active
    # node version and dies on the next node bump. Needs the node from above.
    mise use --global 'npm:hunkdiff@latest' 'npm:@steipete/summarize@latest'
    mise upgrade

    echo "==> depsguard"
    # No Fedora package and no scriptable install; crates.io is the update path.
    # The URL is the sparse index path: de/ps/ for "depsguard".
    dg_latest=$(curl -fsSL https://index.crates.io/de/ps/depsguard \
        | sed -n 's/.*"vers":"\([^"]*\)".*/\1/p' | tail -1)
    dg_current=
    if [ -x "$HOME/.cargo/bin/depsguard" ]; then
        dg_current=$("$HOME/.cargo/bin/depsguard" --version | awk '{print $2}')
    fi
    if [ -z "$dg_current" ] || [ "$dg_latest" != "$dg_current" ]; then
        cargo install --locked depsguard
    fi

    echo "==> capture"
    # go: tool for the same reason as the npm CLIs above.
    mise use --global 'go:github.com/kobamkode/capture@latest'
}

agents() {
    echo "==> pi"
    # pi update is the supported path and no-ops when current. The installer has
    # no --yes and reads its menu from /dev/tty, so setsid plus a piped stdin
    # makes it take the unattended defaults.
    if command -v pi >/dev/null 2>&1; then
        pi update --no-approve
    else
        if [ -L "$HOME/.local/bin/pi" ] && [ ! -e "$HOME/.local/bin/pi" ]; then
            rm -f "$HOME/.local/bin/pi"
        fi
        curl -fsSL https://pi.dev/install.sh | setsid sh
        command -v pi >/dev/null 2>&1 || {
            echo "pi installer finished but pi is not on PATH" >&2
            echo "check $HOME/.local/bin/pi and $HOME/.pi/agent/bin/pi" >&2
            exit 1
        }
    fi

    # Packages come from settings.json: pi installs what it lists on startup.

    echo "==> beads (bd)"
    [ -x "$HOME/.local/bin/bd" ] || \
        curl -fsSL https://raw.githubusercontent.com/gastownhall/beads/main/scripts/install.sh | bash

    echo "==> beads viewer (bv)"
    # bv --update verifies the checksum and no-ops when current. The install is
    # pinned to a commit: curl|bash runs whatever that URL serves.
    if [ -x "$HOME/.local/bin/bv" ]; then
        "$HOME/.local/bin/bv" --update --yes
    else
        curl -fsSL "https://raw.githubusercontent.com/Dicklesworthstone/beads_viewer/9f7d0b703d845f2c050e6fdcd68887414e2b1a3f/install.sh" | bash
    fi
}

main() {
    if [[ $EUID -eq 0 ]]; then
        echo "Run as a regular user, not root." >&2
        exit 1
    fi

    # capture refuses a missing vault rather than creating it, and the vault has
    # to wait for the home clone: created early, it blocks the clone into the
    # same path.
    mkdir -p "$HOME/dev"
    [ -d "$HOME/dev/home" ] && mkdir -p "$HOME/dev/home/wiki/daily"

    case ${1:-all} in
    all)
        packages
        dotfiles
        tools
        # agents stay manual: run `./bootstrap.sh agents` after.
        echo "done. re-login for bash and the docker group to take effect."
        ;;
    packages | dotfiles | tools | agents) "$1" ;;
    *)
        echo "usage: $(basename "$0") [all|packages|dotfiles|tools|agents]" >&2
        exit 2
        ;;
    esac
}

main "$@"
