# ADR-0015: A key stored with another type is left alone

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-13 |
| **Deciders** | Tech lead (mechanism, which types count), PO (wording, remedy) |
| **Related** | Issue 116, decisions 1 to 5; FR-10.2, FR-15.1, FR-16.1, §8.5, §12, M3, M4, NFR-4; CR-36; ADR-0006, ADR-0009, ADR-0013, ADR-0014 |

## Context

- ADR-0013 §3, "Another type", treats a key stored with another type than its line declares as different. The write replaces both value and type, and the run prints `CHANGED`.
- A line's type can be wrong. Overwriting the key then breaks a setting that worked, and the line still reads `CHANGED` (issue 116).
- `converge` has five outcomes: `ok`, `diff`, `changed`, `apply-failed` and `verify-failed` (architecture §6). None of them leaves an item alone without counting it.
- ADR-0013 §3 also says "any other wording" of `read-type` is another type. The module shows such a key as `(unreadable)` and writes it. A type that can't be read can't be named on a line.

## Decision

### 1. What counts as another type

- A key is stored with another type when it exists, `defaults read` and `defaults read-type` both succeed and parse, and the type word is not the declared type. The four words `boolean`, `integer`, `float` and `string` map to the manifest's types as in ADR-0013 §3. Any other word, such as `data` or `dictionary`, is another type.
- A missing key is not another type. It shows `(unset)` and is written (ADR-0013 §3).
- `read-type` output that does not read `Type is <word>` is unreadable, not another type. The key shows `(unreadable)` and is written, and the read-back decides. This replaces "or any other wording" in ADR-0013 §3, "Type".

### 2. What the run does

- **One `WARN` line per intent**, in the compact form, under the intent's area. Its values are the first key of the intent stored with another type, shown as ADR-0013 §3 shows them, for example `0 (integer) → false`. Its result is:

  ```
  kept: stored as <stored word>, declared <type> — fix the type in macos/defaults.conf, or delete the key with defaults delete <domain> <key>, then re-run
  ```

  The domain and key are quoted only when the shell needs it, so the command can be pasted as shown.
- **No key of that intent is written**, including keys that are missing or hold another value.
- **Check mode prints the same line** (FR-16.1).
- **Not counted.** `WARN` has no counter (architecture §7), so the intent appears in no total and does not change the exit code. It restarts no process and records no logout notice. It meets neither `CHANGED` nor `OK`, so M4 is not met until the line is fixed.
- **Width.** The pre-read measures the warned pair, so the area's lines stay aligned (ADR-0013 §2).

### 3. Where it is decided

- The `defaults` module reads every key of an intent once more, live, just before `converge`. If a key is stored with another type, the module logs the `WARN` line itself and skips `converge` for that intent. ADR-0009 lets a module call `log` directly for `WARN`.
- `converge` and its outcomes are unchanged. Nothing is written outside an apply function (architecture §5).

### 4. Replaces

- ADR-0013 §3, "Another type": the overwrite.
- ADR-0013 §3, "Type": "or any other wording".

## Rejected alternatives

- **Overwrite with the declared type** (ADR-0013 §3 as written). A mistake in a line breaks a setting that works, and the line reads `CHANGED`.
- **A sixth `converge` outcome** (issue 116, decision 1 B). Changes the contract and every converge test for the needs of one module.
- **Unparseable `read-type` output as another type** (decision 3 B). The line could not name the stored type.
- **A remedy without the delete command** (decision 2 A). When the stored type is the wrong one, nothing in the run says how to converge.

## Consequences

- Each run reads every key of an area three times: the pre-read, this check, and `converge`'s check. That is one `defaults read` and one `defaults read-type` per key more than ADR-0013 §3.
- A key whose type changes between this check and `converge`'s check, a window of milliseconds, is handled as before this ADR.
- A warned setting is easy to miss in a long run, because the summary's totals do not count it. Its line is yellow.
- A line whose type Apple changes in a new macOS release warns instead of being overwritten (CR-36).

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-13 | Accepted (sprint 9, issue 116, decisions 1 to 5; CR-36). |
