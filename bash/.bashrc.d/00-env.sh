# environment sourced by ~/.bashrc (Fedora sources ~/.bashrc.d/* there)
export EDITOR=nvim

# capture: requires CAPTURE_VAULT (vault root); optional CAPTURE_DAILY_DIR, CAPTURE_DAILY_FORMAT
export CAPTURE_VAULT="$HOME/dev/home/wiki"
export CAPTURE_DAILY_DIR=daily
# machine-local values (hostnames, secrets) stay in an untracked file
[ -f "$HOME/.bashrc.d/99-local.env" ] && . "$HOME/.bashrc.d/99-local.env"
