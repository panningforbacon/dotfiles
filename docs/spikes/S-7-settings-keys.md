# Spike S-7: parser fixtures and the ⚠ keys on macOS 27

| | |
| --- | --- |
| **Issue** | #91 |
| **Date** | 2026-12-11 |
| **macOS** | 27.2.1 (26B131) |
| **Method** | Sprint 8 D1, revised to C on 2026-12-11 |
| **Status** | Done |

## Question

1. What does `defaults` print on macOS 27 for each value type the engine reads, and for a missing key?
2. Which key does each ⚠ row of §8.4 use?

## Answer

**1. `defaults` output on 27.** Each command ran once with no stdin. Stdout and stderr were kept in separate files.

| Capture | Command | Exit | stdout | stderr |
| --- | --- | --- | --- | --- |
| bool | `defaults read com.apple.dock autohide` | 0 | `1` | empty |
| bool type | `defaults read-type com.apple.dock autohide` | 0 | `Type is boolean` | empty |
| int | `defaults read NSGlobalDomain KeyRepeat` | 0 | `2` | empty |
| int type | `defaults read-type NSGlobalDomain KeyRepeat` | 0 | `Type is integer` | empty |
| float | `defaults read com.apple.dock autohide-time-modifier` | 0 | `0.25` | empty |
| float type | `defaults read-type com.apple.dock autohide-time-modifier` | 0 | `Type is float` | empty |
| string | `defaults read com.apple.dock mineffect` | 0 | `scale` | empty |
| string type | `defaults read-type com.apple.dock mineffect` | 0 | `Type is string` | empty |
| missing key | `defaults read com.apple.dock S7NoSuchKey` | 1 | empty | `Error: Could not find key 'S7NoSuchKey' in domain 'com.apple.dock'.` |
| missing key type | `defaults read-type com.apple.dock S7NoSuchKey` | 1 | empty | same line |

What this means for the engine (issues 4 and 6):

- A bool reads back as `1` or `0`, as ADR-0006 assumes.
- A string prints without quotes.
- `read-type` prints `Type is <word>`, with the words `boolean`, `integer`, `float` and `string`.
- A missing key is exit 1 with empty stdout, for both commands. The engine should recognize it by those two facts and show `(unset)` (§8.5). It should not match the stderr wording, which Apple can change between releases.

**2. The ⚠ keys.** Sprint 8 D1, revised, drops the observation step. Each ⚠ row takes the alternative that §8.4's own flag names:

| §8.4 intent | §8.4 key | Key S-7 chose |
| --- | --- | --- |
| Show all file extensions | `com.apple.finder` `AppleShowAllExtensions` | `NSGlobalDomain` `AppleShowAllExtensions` |
| Full path in window title | `com.apple.finder` `UseFullPathInTitle` | `com.apple.finder` `_FXShowPosixPathInTitle` |
| Folders first when sorting | `com.apple.finder` `FXSortFoldersFirst` | `com.apple.finder` `_FXSortFoldersFirst` |

None of the three was observed on 27. Issue 8's M4 check shows whether each one takes effect (D4). The CR below proposes the change for issue 4.

**The other 16 rows** keep their §8.4 keys. Their read-back will pass after a write whether or not the key has an effect, so the M4 check in issue 8 is the only test of effect.

## Proposed CR, for issue 4

- **Section:** §8.4
- **Proposed text:** in the three rows above, the domain and key become the ones in the "Key S-7 chose" column, and the ⚠ flag is cleared. If no ⚠ row remains in §8.4, the sentence that defines ⚠ can be deleted too.
- **Reason:** spike S-7 (sprint 8 D1, revised). §8.4 already names these keys as the common ones. FR-10.1 says the domain and key may change to whatever achieves the intent, and FR-10.2 still requires M4 evidence of effect.
- **Status:** Proposed

## Observations

- The Mac already holds §8.4's desired value for several rows: `autohide` is `1`, `autohide-time-modifier` is `0.25` and `mineffect` is `scale`. NSGlobalDomain `KeyRepeat` is `2`, a sprint 9 row. Issue 8's first run may therefore print `OK` for those rows. An `OK` means the value is set, not that it has an effect, so those rows still need their M4 observation.

## The abandoned by-hand method

- The first method, D1 A, diffed each domain before and after a change made by hand in the UI. It was delivered as `s7-keys.zsh` and dropped by the tech lead as too slow per row.
- That probe's `check` phase printed `No inventory. Run the inventory phase first.` Its `rows` phase refuses to start without an inventory, so no row ran, and the probe changed no setting. No setting was changed by hand during the attempt (tech lead, 2026-12-11). `cleanup` printed `PASS`.

## Limits of this spike

- No key's effect was observed on 27. That is M4's job, in issue 8.
- One key per type was captured. Array, dictionary, data and date values were not, because the manifest has only the four types (ADR-0006).
- A key stored with another type than the manifest declares was not captured, for example an int written as a float. ADR-0013 (issue 4) defines the comparison for that case.

## Appendix: `s7-capture.zsh`

Run as `zsh -f s7-capture.zsh` with the checkout at `~/.dotfiles`. It is checked in the container with `zsh -n` and against a stub `defaults`.

```zsh
#!/bin/zsh -f
# Throwaway capture for spike S-7 (issue 3, method revised 2026-12-11).
# Not project code: output uses print, not lib/log.zsh.
#
# Reads only: `defaults read` and `defaults read-type`, never write or delete.
# Writes only the fixture files, into $DOTFILES_DIR/tests/fixtures/defaults
# (default ~/.dotfiles), and refuses to overwrite one that exists.
#
# For each type, the first candidate key that exists with that type is used.
# The candidates hold system values only, never names or paths (NFR-3).

emulate -R zsh                          # idiom: reset options to zsh defaults at script top level

S7_DEFAULTS=${S7_DEFAULTS:-/usr/bin/defaults}   # overridable for stubs
S7_SW_VERS=${S7_SW_VERS:-/usr/bin/sw_vers}
DEST=${DOTFILES_DIR:-$HOME/.dotfiles}/tests/fixtures/defaults
MISSING='com.apple.dock S7NoSuchKey'

typeset -A CANDIDATES                   # idiom: typeset -A declares an associative array
CANDIDATES=(
  bool   'com.apple.dock|autohide com.apple.dock|show-recents com.apple.dock|mru-spaces com.apple.finder|ShowPathbar NSGlobalDomain|AppleShowAllExtensions'
  int    'NSGlobalDomain|KeyRepeat NSGlobalDomain|InitialKeyRepeat NSGlobalDomain|AppleKeyboardUIMode com.apple.dock|tilesize'
  float  'com.apple.dock|autohide-time-modifier com.apple.dock|autohide-delay com.apple.dock|tilesize NSGlobalDomain|com.apple.sound.beep.volume NSGlobalDomain|com.apple.trackpad.scaling'
  string 'com.apple.dock|mineffect com.apple.finder|FXPreferredViewStyle com.apple.finder|NewWindowTarget com.apple.finder|FXDefaultSearchScope'
)
typeset -A TYPE_WORD=( bool boolean int integer float float string string )

VERSION=$($S7_SW_VERS -productVersion) || { print -r -- "MISS  sw_vers failed"; exit 1 }
RESULT=0

# capture <name> <args...>: run defaults once with no stdin; stdout and
# stderr go to their own files, byte for byte; the exit code is printed.
capture() {
  emulate -L zsh
  local name=$1-captured-$VERSION rc
  shift
  if [[ -e $DEST/$name.stdout.txt || -e $DEST/$name.stderr.txt ]]; then
    print -r -- "MISS  $name exists already; not overwritten"
    RESULT=1
    return 1
  fi
  $S7_DEFAULTS "$@" > $DEST/$name.stdout.txt 2> $DEST/$name.stderr.txt < /dev/null
  rc=$?
  print -r -- "$name | /usr/bin/defaults $* | exit $rc"
  print -r -- "   stdout: $(<$DEST/$name.stdout.txt)"
  print -r -- "   stderr: ${$(<$DEST/$name.stderr.txt)//$'\n'/ }"   # idiom: newlines shown as spaces
}

mkdir -p $DEST || exit 1
print -r -- "== S-7 fixtures, macOS $VERSION ($($S7_SW_VERS -buildVersion)), into $DEST"
for t in bool int float string; do
  found=''
  for pair in ${=CANDIDATES[$t]}; do      # idiom: ${=var} splits the value into words
    d=${pair%%|*} k=${pair#*|}           # idiom: %% and # cut at the | from each side
    if [[ $($S7_DEFAULTS read-type $d $k 2>/dev/null < /dev/null) == "Type is ${TYPE_WORD[$t]}" ]]; then
      found="$d $k"
      break
    fi
  done
  if [[ -z $found ]]; then
    print -r -- "MISS  no candidate key has type ${TYPE_WORD[$t]}. Tell the developer."
    RESULT=1
    continue
  fi
  capture read-$t read ${=found}
  capture read-type-$t read-type ${=found}
done
capture read-missing-key read ${=MISSING}
capture read-type-missing-key read-type ${=MISSING}
print -r -- "== done $(date '+%Y-%m-%d %H:%M')"
exit $RESULT
```

## Changelog

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | 2026-12-11 | Findings from the capture run on the Mac. |
