# wingman-af

macOS menu bar app: a pane beside the followed window that lists the prompts of one Codex session. Plain Swift compiled with `swiftc`, no packages.

- `./test.sh` must pass. `./build.sh` writes `build/wingman-af.app`. Neither installs or starts anything.
- Put rules that can be checked without a window in pure functions (`Sources/Layout.swift`, `Windows.swift`, `Sessions.swift`) and test them in `Sources/SelfTest.swift` or `test.sh`.
- Do not open the app, or grant permissions, unless the user asks.
- Never guess: an unclear window hides the pane, an unclear session name is an error.
- The pane never covers the followed window and never takes the keyboard.
- Codex files are read only. Test data is made up.
- SwiftUI `@State` is avoided so the Command Line Tools alone can build.
