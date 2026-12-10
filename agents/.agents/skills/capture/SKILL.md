---
name: capture
description: "Use when the user captures a thought, snippet, or write-up: saves it as a note in the wiki vault's notes directory, then appends a linked entry with its capture id to today's daily note using the capture tool."
---

# capture

Two writes, one id: the note holds the content, the daily line points at it.

## Steps

1. The note body is the user's text, verbatim. Fix nothing, expand nothing, invent no sections, conclusions, or facts. A one-line thought makes a one-line note — that is correct.
2. Title: short, from the content, sentence case, no trailing period. Slug: 3–5 lowercase hyphenated words from the title.
3. Write the note with the `write` tool to `${CAPTURE_VAULT:-$HOME/dev/home/wiki}/notes/<slug>.md` (`mkdir -p` the folder first if missing):

   ```markdown
   ---
   title: <title>
   created: <YYYY-MM-DD>
   ---

   # <title>

   <body>
   ```

   If `<slug>.md` already exists, append the body under a `## <YYYY-MM-DD>` heading instead of overwriting. Never clobber an existing note.
4. Append the daily entry with the capture tool. Pass a wikilink, never a path, and keep the line free of `|` (it is the id delimiter):

   ```sh
   capture "<title> -> [[<slug>]]"
   ```

   Add `-t` only when the text is a task ("remember to…", "should…"); it renders `- [ ] | HH:MM | id | text`. A note (no `-t`) is the default.
5. Read the entry back and report it, not a summary of it:

   ```sh
   capture -l | tail -1
   ```

6. Reply with the note path and that daily line, id included.

## Order matters

Note first, daily entry second. If `capture` fails (missing binary, `CAPTURE_VAULT` unset, exit 1 with stderr), still report the note path — the content is already safe — and quote the capture error. Never delete or retry-empty the note.

## Check before replying

```sh
v="${CAPTURE_VAULT:-$HOME/dev/home/wiki}"
head -6 "$v/notes/<slug>.md"                 # frontmatter + title + body present
capture -l | tail -1                         # the entry just added
id=$(capture -l | tail -1 | cut -d'|' -f2 | tr -d ' ')
capture find "$id"                           # resolves to that same line
```

All three must show the same text. If `capture find "$id"` returns nothing, the entry did not land — say so instead of claiming success.
