# Sprint 3 backlog — Per-machine identity

| | |
| --- | --- |
| **Status** | Draft 0.1, for PO and tech lead review |
| **Milestone** | `Sprint 3 — Per-machine identity` |
| **Goal** | A first run asks for per-machine values once; changing `COMPUTER_NAME` renames the Mac. |
| **How to use this file** | Create the milestone and issues by hand, as described in `docs/backlog/sprint-01.md`. New label needed: `epic/inputs`. |

## Decisions needed before the sprint starts

| ID | Question | Recommendation | Owner |
| --- | --- | --- | --- |
| D1 | No document says how `.env` is read or written. Sourcing it runs any line as code, which ADR-0006 rejects for `defaults.conf` (DEC-25). Loading the keys as plain shell variables has a second problem: `GIT_AUTHOR_NAME` and `GIT_AUTHOR_EMAIL` are environment variables git itself reads, so an exported copy would change the author of any commit a child process makes. | New ADR-0010 (issue 1). `.env` is parsed, never sourced: one `KEY=value` per line, `#` comments and blank lines kept, quotes removed on read. Values are written back single-quoted. Keys load into one associative array, `INPUTS`, which is never exported. An unknown key prints one `WARN` and is ignored. The file is rewritten through a temporary file and a rename, so an interrupted write never leaves half a file. | Tech lead |
| D2 | FR-3.3 applies the computer name to all three identifiers. macOS accepts any text as the computer name, but the local hostname takes only letters, digits and hyphens. A name such as `Bacon's MacBook Air` cannot be applied as written to all three. | Approve CR-24 (issue 1): the computer name is applied as written; the local hostname and the hostname are derived from it by turning spaces into hyphens and dropping every other character outside `A-Z a-z 0-9 -`, which is what System Settings does. A name that derives to an empty hostname is refused at the prompt. The alternative is restricting `COMPUTER_NAME` to hostname characters, which loses the display name. | PO |
| D3 | FR-3.1 says `GIT_AUTHOR_EMAIL` defaults to the GitHub no-reply address. That address contains the GitHub account ID, which the program cannot know before the GitHub login in sprint 7. So there is no default to offer in sprint 3. | Approve CR-25 (issue 1): `GIT_AUTHOR_EMAIL` must be a GitHub no-reply address. The prompt shows the format, and an answer not ending in `@users.noreply.github.com` is refused and asked again. This enforces NFR-3, which already says the git email is the no-reply address. | PO |
| D4 | Architecture §7 says only `lib/log.zsh` prints. A prompt that reads a typed value needs prompt text, and `read`'s own prompt prints outside `log`. | Record in ADR-0010: each key gets one `ACTION` line naming the key and what to type, then `read` waits on the next line with no prompt text of its own. No new exception to §7. The run asks for all missing keys one after another, with nothing else in between, and that counts as one manual stop (FR-3.2, M2). | Tech lead |

## Consequences of developing on macOS 26

- The `scutil` fixtures captured this sprint are macOS 26 output, and their file names carry the version (DEC-37).
- The live checks in this sprint repeat on macOS 27 in sprint 8.

## Suggested order

1 → 2 → 3 → 4. Issue 1 records D1 to D4, so issues 2 to 4 build against written decisions. Issue 3 depends on issue 2's prompt function. Issue 4 depends on issue 3, which loads `COMPUTER_NAME`.

## Issues

### Issue 35: ADR-0010 and PRD v1.6 for per-machine inputs
- **Labels:** type/chore, epic/release
- **Milestone:** Sprint 3 — Per-machine identity

**Why.** FR-3 leaves the `.env` format, the hostname rule and the email default open, and one of them cannot be met as written (D2, D3). The prompt needs a rule that keeps §7 intact (D4).

**Proposed text, CR-24 (FR-3.3).** "Apply the computer name to all of the machine's name identifiers. The computer name is used as written. The local hostname and the hostname are derived from it: spaces become hyphens, and every other character outside letters, digits and hyphens is dropped. A name that derives to an empty hostname is refused at the prompt."
*Reason:* the local hostname accepts only letters, digits and hyphens (D2).

**Proposed text, CR-25 (FR-3.1, the `GIT_AUTHOR_EMAIL` key).** "`GIT_AUTHOR_EMAIL`, which must be a GitHub no-reply address (`ID+USERNAME@users.noreply.github.com`, FR-9.4, NFR-3)."
*Reason:* the program cannot build the address before the GitHub login (D3).

**Tasks**
- Write `docs/adr/0010-per-machine-inputs.md` from D1 and D4.
- Add CR-24 and CR-25 to a new `docs/prd-v1.6-change-requests.md`; PO approves or rejects each.
- Merge the approved CRs into `docs/prd.md` as v1.6, in one commit, with a changelog row (working agreements §6).
- `docs/architecture.md`: §2 lists the new change-request file; §5 names `INPUTS` as the shared state from `inputs`, in place of "the `.env` values"; §6 adds `ask` to the manual-stop helpers in `lib/prompt.zsh`; §10 adds ADR-0010.
- Upload the changed `docs/` files to the Project.

**Acceptance criteria**
- [ ] ADR-0010 is accepted and listed in architecture §10.
- [ ] `docs/prd.md` is v1.6, and every approved CR in the v1.6 file is marked merged.
- [ ] No document says the program supplies a default for `GIT_AUTHOR_EMAIL`.
- [ ] `scripts/check` passes.

### Issue 36: Prompt library — ask for a value at a manual stop
- **Labels:** type/story, epic/engine
- **Milestone:** Sprint 3 — Per-machine identity

**Story.** As the stakeholder, I want every typed answer collected the same way, so that a prompt always tells me what to type and never appears in check mode.

**Scope.** New `lib/prompt.zsh` with `ask` and `bail` (architecture §6, ADR-0010), sourced by `bin/provision`. `wait_for_user` is not needed until sprint 7 and is left out.

**Acceptance criteria**
- [ ] `ask <subject> <message> <validator>` prints one `ACTION` line, reads one line from the terminal, and returns the answer in `REPLY` (ADR-0010).
- [ ] An empty answer, or one the validator refuses, prints one `WARN` naming the problem and asks again. The validator is a function name, so the library knows nothing about the keys.
- [ ] Ctrl-C at the prompt ends the run with exit 130, and the keep-alive stops, as in sprint 2.
- [ ] When stdin is not a terminal, `ask` reads nothing and returns 2, so the caller can bail out.
- [ ] `bail <message>` prints one `ACTION` line and returns 2 (architecture §6).
- [ ] In check mode, `ask` never reads (architecture §6). The caller reports the `DIFF`.
- [ ] Nothing in the library prints except through `log` (architecture §7).
- [ ] Fixture tests cover a valid answer, an empty answer, a refused answer, no terminal, and check mode. The terminal cases run in a pseudo-terminal (`zsh/zpty`), as `tests/provision_spec.zsh` already does.

### Issue 37: Inputs stage — load `.env` and ask once for missing keys
- **Labels:** type/story, epic/inputs
- **Milestone:** Sprint 3 — Per-machine identity

**Story.** As the stakeholder, I want the first run to ask for this Mac's name and my git identity in one stop and remember the answers, so that later runs ask nothing.

**Scope.** New `modules/inputs.zsh` with `mod_inputs_run`, added to the stage array between `preflight` and `security` (architecture §4). FR-3.1, FR-3.2 and FR-3.5, with ADR-0010 and CR-25.

**Acceptance criteria**
- [ ] `.env` is parsed, never sourced; its keys load into `INPUTS`, which is not exported (ADR-0010).
- [ ] All three keys present and non-empty → one `OK` line per key, and no prompt (FR-3.2).
- [ ] `.env` missing, or any key missing or empty → one stop that asks for each such key in `.env.example` order, then writes the answers to `.env` (FR-3.2, D4).
- [ ] Writing `.env` keeps every existing line and comment, replaces only empty values, and appends missing keys. A read-back confirms each written key before one `CHANGED` line per key (CR-18).
- [ ] `COMPUTER_NAME` that derives to an empty hostname is refused at the prompt (CR-24). `GIT_AUTHOR_EMAIL` that is not a no-reply address is refused at the prompt (CR-25).
- [ ] With `--check`, a missing or empty key → one `DIFF` line per key; nothing is asked and `.env` is not touched (FR-16.1).
- [ ] stdin not a terminal and a key missing → one `ACTION` line naming the missing keys and the file to edit, and the stage returns 2.
- [ ] An unknown key in `.env` → one `WARN` naming it; the run continues (ADR-0010).
- [ ] `git status` does not list `.env` after a run (FR-3.1).
- [ ] The parser and the writer are pure functions over text, fixture-tested with: no file, all keys set, empty values, quoted values, a value with spaces and an apostrophe, comments, an unknown key, and a malformed line.
- [ ] The second consecutive run asks nothing and makes zero changes (M3).

### Issue 38: Rename the Mac from `COMPUTER_NAME`
- **Labels:** type/story, epic/inputs
- **Milestone:** Sprint 3 — Per-machine identity

**Story.** As the stakeholder, I want editing `COMPUTER_NAME` and re-running to rename the Mac everywhere, so that `.env` is the only place I ever change it.

**Scope.** Three converge items in `modules/inputs.zsh`: computer name, local hostname and hostname (FR-3.3, FR-3.4, CR-24). The writes need root, so this stage stays before the first `brew` command (architecture §4, ADR-0008).

**First task.** On the Mac, confirm that `scutil --get` reads all three names without root, and capture its output to `tests/fixtures/`, including the output when the hostname is not set. If reading needs root, stop and report.

**Acceptance criteria**
- [ ] Each identifier that differs from its desired value → one `CHANGED` line, after the read-back confirms it (FR-3.3, CR-18).
- [ ] Each identifier already correct → one `OK` line; apply is not called (FR-14.1).
- [ ] A hostname that is not set counts as different and is set.
- [ ] Changing `COMPUTER_NAME` in `.env` and re-running renames the Mac (FR-3.4).
- [ ] The writes run through `sudo` with the ticket from preflight, with no prompt (FR-2.3).
- [ ] With `--check` → one `DIFF` per identifier that differs; no password prompt and no change (FR-16.1).
- [ ] With `--check` and `COMPUTER_NAME` missing → one `NOTE` per identifier saying it is checked once the key is set.
- [ ] The derivation rule is a pure function, fixture-tested with a plain name, spaces, an apostrophe, non-ASCII letters, and a name that derives to nothing (CR-24).
- [ ] The `scutil` path is overridable for tests, as `DOTFILES_SOCKETFILTERFW` is in sprint 2.
- [ ] The second consecutive run makes zero changes (M3).

**Live test note.** This renames the only Mac. The tech lead picks the test name and sets the original name back in `.env` afterwards, which exercises FR-3.4 a second time.

## Sprint review: what the PO runs

1. Move `.env` aside. `bin/provision --check`: no prompt; three `DIFF` lines for the keys; `NOTE` lines for the name identifiers.
2. `bin/provision`: one password prompt, then one stop that asks for three values; three `CHANGED` lines for the keys; the name identifiers `CHANGED` or `OK`.
3. `git status`: `.env` not listed.
4. `bin/provision` again: no question; every key and identifier `OK`.
5. Change `COMPUTER_NAME` in `.env`, then `bin/provision`: the three identifiers `CHANGED`. `scutil --get ComputerName`, `LocalHostName` and `HostName` show the new values.
6. Set the original name back in `.env` and run once more.

## Suggested follow-ups, not in this sprint

- Sprint 7: `wait_for_user` in `lib/prompt.zsh` for the GitHub login stop, and the git identity file rendered from `INPUTS` (FR-9.4, ADR-0007).
- Sprint 8: repeat the `scutil` captures and the rename check on macOS 27 (DEC-37).
- Sprint 10: the README explains `.env` and the rename (DoD).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 0.1 | 2026-12-06 | First draft. |