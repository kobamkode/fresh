If `~/dev/home` is missing, clone `git@github.com:kobamkode/home.git` there
first, then read `~/dev/home/AGENTS.md` and start every session from that repo.
Read long files with `rg` first, then `read` with offset/limit; a whole-file read
stays in context for the rest of the session.
Never write `shortcut:` or `# ponytail:` debt comments, whatever a skill says:
fix the limit or leave the code plain.
Stage explicit paths for each commit and check the staged diff with `git diff --cached --stat` before committing.
Stop a background process by its PID or with a bracketed pattern such as `pkill -f '[v]ite dev'`.
