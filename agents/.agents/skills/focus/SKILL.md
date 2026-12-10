---
name: focus
description: "Use when the user wants a focus session: pick one captured task, explore the topic properly, and capture the thinking back into the wiki vault's notes directory. Runs capture move, lists tasks, then hands the write-up to the capture skill."
---

# focus

One task, real research, captured result. The session is not done until the thinking is in `notes/` and the task line says what happened to it.

## Steps

1. Carry backlog forward: `capture move`. It moves yesterday's unfinished tasks into today and keeps their ids. Report what moved in one line; skip silently if nothing moved.
2. List today: `capture -l`, then keep only the open tasks:
   ```sh
   capture -l | grep -E '^- \[ \]' || echo "(no open tasks)"
   ```
   Nothing open? Widen to the week (`capture -l -w | grep -E '^- \[ \]'`) and say which day each task came from.
3. Pick exactly one. If the user already named it, use it — never re-ask. Otherwise show the open tasks with their ids and ask which one, once. One focus item per session is the point.
4. Pull the task text with `capture find <id>`. Do **not** shell out to `capture ask` from inside this session — it starts a nested agent and inherits the terminal. `capture ask <id>` is the human's path from a plain shell.
5. Explore for real: read the code, fetch the docs, run the command, delegate the search. Then write the finding down as a short answer — decision, evidence, next action. No wall of notes-as-transcript; the note is what future-you needs, not the whole path.
6. Capture it by running the **capture skill** (`skills/capture`): note in `notes/`, linked daily entry with its id. Put `from_capture: <task id>` in the note's frontmatter so the note traces back to the task.
7. Close the loop on the task line. Done:
   ```sh
   hit=$(capture find <id>); sed -i "/| <id> |/s/^- \[ \] /- [x] /" "${hit%%:*}"
   ```
   Not done — say why, and capture the follow-up as a new task (`capture -t "<next action>"`). Never flip a box the user has not seen closed.
8. Reply: the answer, the note path, and the task's new state (`[x]` or the follow-up id). Then stop: a second task needs the user to ask for one.

## Check before replying

```sh
capture find <task id>     # its line reflects reality: [x], or still [ ] with a follow-up captured
capture -l | tail -1       # the note entry from step 6, with its id
```

Both must be true statements about what happened. If step 5 produced no finding worth keeping, say so and capture nothing rather than a stub note.
