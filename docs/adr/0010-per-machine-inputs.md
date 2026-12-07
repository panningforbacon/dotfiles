# ADR-0010: Per-machine inputs: the `.env` format and the prompt

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-06 |
| **Deciders** | Tech lead (format, parsing, prompt), PO (hostname rule, email rule) |
| **Related** | Sprint 3 decisions D1 to D4; DEC-25; FR-3.1–FR-3.5, FR-9.4, FR-15.4, FR-15.8, FR-16.1, NFR-3, M2; CR-24, CR-25, CR-26; ADR-0006, ADR-0007, ADR-0008, ADR-0009 |

## Context

- FR-3 puts the per-machine values in `.env`, but no document says how the file is read or written.
- Sourcing `.env` would run every line as code. ADR-0006 rejects that for `macos/defaults.conf` (DEC-25), and the same reasoning holds here.
- `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL` are also environment variables that git reads. If the program held the values in shell variables with those names, one `export` would change the author of every commit a child process makes.
- `docs/architecture.md` §7 says only `lib/log.zsh` prints. A prompt for a typed value needs prompt text, and the prompt text of `read` prints outside `log`.
- FR-3.2 asks for every missing key in a **single** stop, and M2 counts stops.
- Later stages use the values: the computer name in the `inputs` stage itself (FR-3.3), and the git identity file in the `identity` stage (FR-9.4, ADR-0007).

## Decision

**`.env` is parsed, never sourced.**

- The known keys, and their order, are the keys of `.env.example`. Today they are `COMPUTER_NAME`, `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL` (FR-3.1).
- One `KEY=value` per line, split at the first `=`. Blank lines and lines starting with `#` are comments.
- On read, a value wrapped in matching single or double quotes loses them. Nothing else is interpreted: no escapes, no variable expansion, no command substitution.
- An unknown key prints one `WARN` naming it and is ignored. The run continues.
- The keys load into one global associative array, `INPUTS`, keyed by key name. It is never exported. Later stages read `INPUTS`, never `.env` (`docs/architecture.md` §5).

**Writing `.env`.**

- Values are written single-quoted, for example `COMPUTER_NAME='Bacon's MacBook Air'`. The reader removes only the outer quotes, so an apostrophe inside needs no escape.
- Every existing line and comment is kept. A key whose value is empty is replaced on its own line. A missing key is appended. A missing `.env` is created with the answered keys, in `.env.example` order.
- The new content is written to a temporary file in the repo root, then renamed over `.env`. An interrupted write therefore never leaves half a file.
- Each written key is read back before its `CHANGED` line (CR-18).

**The prompt: one stop, no new exception to `docs/architecture.md` §7.**

- For each missing or empty key, in `.env.example` order, the program prints one `ACTION` line naming the key and what to type. `read` then waits on the next line, with no prompt text of its own.
- The keys are asked one after another, with nothing else in between. Together they count as one manual stop (FR-3.2, M2).
- `lib/prompt.zsh` provides `ask <subject> <message> <validator>`:
  - it prints the `ACTION` line, reads one line from the terminal, and returns the answer in `$REPLY`;
  - an empty answer, or one the validator refuses, prints one `WARN` naming the problem and asks again;
  - the validator is the name of a function, so the library knows nothing about the keys;
  - when stdin is not a terminal, `ask` reads nothing and returns 2, so the caller can bail out;
  - in check mode, `ask` never reads, and the caller reports a `DIFF` for each missing key (FR-16.1).
- Answers are not secrets (FR-3.5), so typing echoes.

**Validation.**

- `COMPUTER_NAME`: refused when it derives to an empty hostname. The computer name is applied as written. The local hostname and the hostname are derived from it: spaces become hyphens, every other character outside ASCII letters, digits and hyphens is dropped, and leading and trailing hyphens are dropped (CR-24).
- `GIT_AUTHOR_NAME`: any non-empty answer.
- `GIT_AUTHOR_EMAIL`: refused unless it ends in `@users.noreply.github.com`. The `ACTION` line shows the format `ID+USERNAME@users.noreply.github.com`. The program offers no default, because the GitHub account ID is unknown until the GitHub login in the `identity` stage (CR-25, CR-26, NFR-3).

## Rejected alternatives

- **Sourcing `.env`.** Shortest to write, but any line runs as code, and a typo becomes a command (DEC-25).
- **One shell variable per key.** The names match git's own environment variables, so a single `export` would change commit authors in child processes. An associative array keeps the values out of that namespace.
- **`read` with its own prompt text** (`read "?Computer name: "`). The prompt would print outside `log`, which needs a new exception to `docs/architecture.md` §7.
- **Restricting `COMPUTER_NAME` to hostname characters.** One value would fit all three identifiers, but the Mac would lose its display name (D2).
- **A default email built from the GitHub API.** Impossible before the GitHub login, which comes five stages later (D3).

## Consequences

- `.env` is not shell syntax: a single-quoted value that contains an apostrophe breaks if a shell sources it. Nothing in the repo sources it.
- Adding a per-machine key means adding it to `.env.example`. A key that needs more than a non-empty check also needs a validator function in the `inputs` module.
- A run without a terminal and with a key missing stops with one `ACTION` line naming the missing keys and the file to edit, and the stage returns 2.
- The parser, the writer, the hostname derivation and the validators take text and return text, so they are fixture-tested without a terminal (ADR-0004). The prompt itself is tested in a pseudo-terminal.
- A malformed line, such as one with no `=` or shell syntax like `export KEY=value`, and a key set twice, each print one `FAIL` naming the line, and the stage returns 1 without asking or writing.
- A value already in `.env` that its validator refuses prints one `FAIL` naming the key, and the stage returns 1. The program never overwrites a value the user wrote.
- A value of only spaces and tabs counts as empty.
- The temporary file is `.env.tmp` in the repo root. `.gitignore` lists it, so an interrupted write never shows in `git status`.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-06 | Accepted (sprint 3, issue 1; decisions D1 and D4). |
| 1.1 | 2026-12-07 | Consequences: malformed lines, repeated keys, invalid values already in `.env`, blank values, and the temporary file's name (issue 37). |
