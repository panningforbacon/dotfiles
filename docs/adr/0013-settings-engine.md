# ADR-0013: The settings engine, restarts and M4 evidence

| | |
| --- | --- |
| **Status** | Accepted. Partly superseded by ADR-0014: the module column (§5, last sentence), the restart map's entries and order (§6), how a home path shows (§2, §3), and the evidence record (§8, and the consequence on the M4 observation). Partly superseded by ADR-0015: a key stored with another type (§3, "Another type", and "or any other wording" under "Type"). |
| **Date** | 2026-12-11 |
| **Deciders** | Tech lead (converge option, comparison, restarts), PO (evidence record) |
| **Related** | Sprint 8 decisions D2, D3, D4, D6; issue 92 decisions 2 to 5; spike S-7; DEC-22, DEC-23, DEC-25; FR-10.1–FR-10.3, FR-14, FR-15.1, FR-15.6, FR-16.1, §8.4, §8.5, M3, M4, NFR-4; CR-18, CR-32; ADR-0004, ADR-0006, ADR-0009 |

## Context

- §8.5 prints each settings intent as one compact line: `<label> .... <current> → <desired>   <result>`. Architecture §6 and ADR-0009 give that message to the `defaults` module. `converge` writes every message itself, in fixed phrasing, so the module has no way to supply it (sprint 8, D2).
- The arrows and the result column align within an area (§8.5 excerpt). The module therefore needs the widest label and the widest pair of values of an area before that area's first line.
- ADR-0006 compares values "normalized by type" but does not say how, nor what happens when a key is stored with a type other than the declared one.
- FR-10.3 asks the run to restart the Dock and Finder. No document says which setting restarts which process, when, or what the run prints (D3).
- FR-10.2 and M4 want evidence of effect per setting. ADR-0006 says evidence "can be recorded per header" but names no file (D4).
- The other modules run Apple's tools by full path, overridable so tests can use stand-ins (ADR-0004).
- Spike S-7 captured, on macOS 27.2.1 (26B131), what `/usr/bin/defaults` prints for each type and for a missing key (`docs/spikes/S-7-settings-keys.md`, `tests/fixtures/defaults/`).

## Decision

### 1. `converge --format <fn>`

```zsh
converge [--passthrough | --format <fn>] <subject> <desired> <remedy> <check_fn> <apply_fn> <verify_fn> [args...]
```

- **Valid only as the first argument**, as `--passthrough` is. The two options therefore exclude each other. `--format` with no function name, a name that is not a defined function, and `--format` among the six fixed arguments are each one `FAIL` before anything runs, in check mode too (architecture §6).
- **When it runs.** Check, apply and verify run exactly as without the option. Once the outcome is known, `converge` calls:

  ```zsh
  <fn> <outcome> <observed> <result> <found> [args...]
  ```

  | Argument | Value |
  | --- | --- |
  | `outcome` | `ok`, `diff`, `changed`, `apply-failed` or `verify-failed` |
  | `observed` | check's output |
  | `result` | apply's output; on `apply-failed`, the text `converge` would quote (`<apply_fn> exited <n>` when apply printed nothing); empty when apply did not run |
  | `found` | verify's output; empty when verify did not run |
  | `[args...]` | the item's own arguments, as the three functions receive them |

- **What it prints.** `fn` runs in a subshell with its output captured and joined, like the other three. `converge` logs that output with an empty subject, so the line shows the message alone (`log` with an empty subject, ADR-0009).
- **Status, stream and counters stay in `converge`.** The outcome alone decides them, as in architecture §6's table.
- **A formatter that fails** (non-zero exit, or no output) does not change the item's status. `converge` logs its own standard line for that outcome instead, so the item still prints exactly one line.

### 2. The compact line

```
<label> <dots>  <current> → <desired><spaces><result>
```

- **Label:** the intent text of the header in `macos/defaults.conf` (ADR-0006, DEC-22), without the `[logout]` flag.
- **Label column.** Within one area, the width is the longest label plus 4. Each label is followed by one space and enough dots to reach that width, so the shortest run of dots is 3. Widths count characters, not bytes.
- **Value column.** The text `<current> → <desired>` is padded with spaces to the longest such text in the area plus 4, and the result follows it, as in §8.5's excerpt. A pair that grew since the pre-read keeps two spaces before the result.
- **Widths come from a read-only pre-read** (issue 92, decision 2). Before an area's first line, the module reads every key of the area once, with `defaults read` and `defaults read-type`, and computes both widths. The check of each intent then reads again, live. A value that changes between the two reads can shift that one line by a few columns. Nothing else depends on the pre-read.
- **An intent with several keys** shows one key's values: the first key, in file order, whose value or type differs from the declaration. If none differs, the first key. The pre-read uses the same rule.
- **Results** (§8.5):

  | Outcome | Status | Result |
  | --- | --- | --- |
  | `ok` | `OK` | `no change` |
  | `diff` | `DIFF` | `would change` |
  | `changed` | `CHANGED` | `verified`, or `verified · needs logout` for a `[logout]` intent (DEC-23) |
  | `verify-failed` | `FAIL` | `read-back: <value> — <remedy>` |
  | `apply-failed` | `FAIL` | `write failed: <defaults' message> — <remedy>` |

  §8.5 names no result for a failed write, and its `read-back:` result carries no remedy, which FR-15.1 requires on every `FAIL`. Both `FAIL` results therefore end with `— <remedy>`, as every other `FAIL` line does. The remedy for a failed read-back is `the key may have no effect on this macOS version: check docs/m4-evidence.md, then fix the key in macos/defaults.conf`. The remedy for a failed write is `fix what defaults reported, then re-run`, after `defaults`' own message.

### 3. Reading, normalizing and comparing values

Facts below were captured on macOS 27.2.1 (26B131) by spike S-7.

- **Read.** The value with `defaults read <domain> <key>`, the type with `defaults read-type <domain> <key>`. Both run with no stdin, and stdout and stderr are kept apart.
- **Missing key.** Exit 1 with empty stdout, from either command. It shows as `(unset)` (§8.5). The stderr wording (`Error: Could not find key …`) is never matched, because Apple can change it.
- **Unreadable.** Any other failure, or exit 1 with output on stdout, shows as `(unreadable)` and counts as different. In a normal run the write and the read-back then decide the result. In check mode it is a `DIFF`, the known check-mode gap for every module (sprint 8, follow-ups).
- **Type.** `read-type` prints `Type is <word>`. The words `boolean`, `integer`, `float` and `string` map to the manifest's `-bool`, `-int`, `-float` and `-string`. Any other word, or any other wording, is another type.
- **Same type: compare by value.**

  | Type | Read back as | Compared as | Shown as |
  | --- | --- | --- | --- |
  | `bool` | `1` or `0` | the declared `true` becomes `1`, `false` becomes `0` | `true` or `false` |
  | `int` | a decimal integer, e.g. `2` | integers (zsh integer arithmetic) | as read |
  | `float` | a decimal, e.g. `0.25` | numbers (zsh floating-point arithmetic), so `0` equals `0.0` | as read |
  | `string` | the text, without quotes | exact text, after the parser's `~` expansion (ADR-0006) | as read |

- **Another type: different** (issue 92, decision 3). An intent declared `-bool true` whose key is stored as an integer `1` differs, and the line shows the stored type after the value: `1 (integer) → true`. The write with the declared type replaces both value and type, so the second run prints `OK` (M3).
- **Write.** Every key of an intent that differs is written with `defaults write <domain> <key> -<type> <value>`, in file order, each value one argument, never through `eval` (DEC-25). Apply stops at the first key whose write fails and prints `defaults`' message.
- **Verify.** Every key is read back. `CHANGED` only when every key matches the declared value **and** type (ADR-0006, CR-18). Otherwise `FAIL` with the first mismatching key's value, and its type when the type differs.

### 4. Check mode

- The pre-read and the check run, because both only read. Apply, verify and the restarts never run (FR-16.1).
- A differing intent prints `DIFF` with `would change`. No restart line is printed.

### 5. Output order and log modules

One `[defaults]` block wraps the areas (issue 92, decision 4):

1. `log_start defaults`, then the manifest check, then the screenshot folder item (FR-10.4). A mistake in the manifest ends the stage at the check, before any write (issue 94, decision 3).
2. Each area, in the order its first header appears in `macos/defaults.conf`: `log_start defaults.<area>`, one line per intent, `log_finish`.
3. `LOG_MODULE=defaults`, set directly as the summary does (architecture §7). Calling `log_start defaults` again would zero the counters of step 1.
4. The restart items, then `log_finish` for `[defaults]`, whose counts cover only the screenshot folder and the restarts.

A module name longer than 16 characters shifts its lines right by the difference (architecture §7, sprint 8 D6).

### 6. Restarts

- **The map** is fixed in the module: `com.apple.dock` restarts `Dock`, `com.apple.finder` restarts `Finder`. A domain absent from the map restarts nothing. A new setting in a mapped domain needs no logic change (NFR-4). A new domain that needs a restart costs one map line.
- **When.** After every area has converged. A process restarts once per run, and only when at least one intent with a key in its domain printed `CHANGED`. Order: Dock, then Finder.
- **The item.** Each restart is one converge item under `[defaults]`, with subject `Dock` or `Finder` and desired state `running`:
  - before the item, the module reads the process's current ID with `pgrep -x -U <user ID> <process>` and passes it in `[args...]`. Only the user's own process counts: `killall` without root leaves other users' processes running, and their IDs would hide whether this user's process came back (issue 95, decision 2);
  - check prints `restart pending` and returns 1, because the module only creates the item when a restart is due;
  - apply runs `killall <process>` and prints `restarted`;
  - verify polls the same `pgrep` every 0.5 seconds for up to 10 seconds, until it finds an ID other than the old one, and prints `running`, or `no new process` when the wait ends. launchd starts both processes again by itself.
- **Changed intents.** `converge` returns 0 for `OK`, `DIFF` and `CHANGED` alike, so an intent counts as changed when its area's `changed` counter in `LOG_COUNTS` rises during its item (issue 95, decision 1).
- **Line:** `Dock: restarted — verified`, in `converge`'s standard phrasing, without `--format`.
- **Failure.** A failed `killall`, or no new process within the wait, is one `FAIL`, such as `Dock: expected running, found no new process — log out and back in, then re-run` (issue 95, decision 3).
- **Never in check mode.**

### 7. Test overrides

The module defines four globals, each overridable before it is sourced, as `modules/identity.zsh` does:

| Global | Default | Purpose |
| --- | --- | --- |
| `DOTFILES_DEFAULTS` | `/usr/bin/defaults` | read, read-type, write |
| `DOTFILES_KILLALL` | `/usr/bin/killall` | restart |
| `DOTFILES_PGREP` | `/usr/bin/pgrep` | process ID before and after a restart |
| `DOTFILES_RESTART_WAIT` | `10` | seconds verify waits for the new process |

Apple's tools run by full path, so no other `defaults`, `killall` or `pgrep` on `PATH` is the one that runs.

### 8. M4 evidence

`docs/m4-evidence.md` holds one row per §8.4 intent, with the macOS build, the date, what was observed in the UI, and the result: `verified`, `unverified` with the reason, or `dropped` with the PO's approval (sprint 8, D4). The stakeholder fills a row after the run that wrote the setting. The file is a test record, kept apart from `macos/defaults.conf`, because its rows change with each macOS version.

## Rejected alternatives

- **The module runs check, apply and verify itself and calls `log` directly** (D2 B). Breaks architecture §5 and puts check-mode handling in a second place, the reason sprint 4 D1 rejected the same idea for Homebrew.
- **A `[restart <process>]` flag on the header** (D3 B). Changes ADR-0006's format and needs a superseding ADR for one sprint 9 row.
- **Labels aligned, values separated by fixed spaces** (decision 2 B), or **a fixed value-column width** (decision 2 C). The first leaves the result column ragged; the second either wastes width or overflows.
- **A key stored with another type counts as equal when the normalized value matches** (decision 3 B). The stored type would stay wrong for good, and nothing would show it.
- **A second `[defaults]` block for the restarts** (decision 4 B), or **a `defaults.restart` module** (decision 4 C). The first zeroes the screenshot item's counters when the block starts again. The second contradicts D3.
- **Recognizing a missing key by its stderr wording.** Apple can reword it between releases (S-7).
- **Evidence as comments in `macos/defaults.conf`** (D4 B). Mixes data with a test record that changes per macOS version.

## Consequences

- `lib/converge.zsh` gains one option, and its existing outcomes stay unchanged. Its misuse messages name both options, so the expected usage text in its tests changes (issue 94, decision 2).
- The pre-read adds one `defaults read` and one `defaults read-type` per key per run.
- The restart map follows the domain, not the area. A setting that Finder shows but that lives in another domain, such as the `NSGlobalDomain` key CR-32 gives *Show all file extensions*, does not restart Finder. If M4 shows that such a row needs a restart, that row's domain needs a map line.
- A read-back that matches proves the write, not the effect. Only the M4 observation shows effect (sprint 8, D1 revised).
- Both `FAIL` results carry a remedy that §8.5's Result column does not show. FR-15.1 requires one, and the phrasing matches every other `FAIL` line.

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-11 | Accepted (sprint 8, issue 92; D2, D3, D4; issue 92 decisions 2 to 5; spike S-7). |
| 1.1 | 2026-12-12 | §2: the value column matches §8.5's excerpt. §5: the manifest is checked before the folder. Consequences: converge's usage text names both options (issue 94). |
| 1.2 | 2026-12-12 | §6: `pgrep` limited to the user's processes, the timeout phrase, and how the module tells a changed intent (issue 95, decisions 1 to 3). |
| 1.3 | 2026-12-13 | Status only: names the parts ADR-0014 supersedes (sprint 9, D1, D3, D5 and D4 revised; CR-33, CR-34; issue 109). The decision text is unchanged. |
| 1.4 | 2026-12-13 | Status only: names the parts ADR-0015 supersedes (issue 116; CR-36). The decision text is unchanged. |