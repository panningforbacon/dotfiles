# Settings manifest fixtures

Small hand-written manifests in the format of `macos/defaults.conf`, fed to
the manifest parser in `modules/defaults.zsh`. They are not command output.

Files named for an error each hold one mistake. Their first line is a note,
so the reported line number is never 1. `adr-example.conf` is the example
from ADR-0006, copied unchanged.

`engine.conf` feeds the settings engine's tests (ADR-0013): three areas, the
dock's intents split around another area, a `[logout]` intent, an intent
with two keys, and every type.

`restarts.conf` feeds the restart tests (ADR-0013 §6): one intent in
`com.apple.dock`, one in `com.apple.finder`, and one in
`com.apple.desktopservices`, which restarts nothing.

`screenshots.conf` feeds the home folder display tests (ADR-0014 §3): the
three screenshot intents of `macos/defaults.conf`, the location under the
home folder. `com.apple.screencapture` restarts nothing.
