# wingman-af

wingman-af is a macOS menu bar app that keeps a narrow pane beside the Codex window, listing the prompts you typed in that session. It is for people who run long Codex sessions on a Mac and lose track of what they have already asked for.

Started Wed 25 Nov 2026 as a private tool. This public copy was cleaned up and published, with a fresh history, on Wed 23 Dec 2026.

![The pane beside a Codex window: it lists every prompt of the session, scrolls, follows the window when it moves, and folds into a thin strip](docs/demo.gif)

## Requirements

- macOS 14 or later.
- Xcode or the Command Line Tools (`xcode-select --install`), for `swiftc`.
- Codex session files on this Mac, in `~/.codex` or wherever `CODEX_HOME` points.

## Install

```sh
git clone https://github.com/alex-foster-personal/wingman-af
cd wingman-af
./build.sh
mkdir -p ~/Applications
cp -R build/wingman-af.app ~/Applications/
open ~/Applications/wingman-af.app
```

The build is signed ad hoc for your own machine. Nothing starts it at login.

## Use

Bring Codex to the front. The pane appears to the right of its window, or to the left if there is no room on the right. It never covers that window. If neither side has room, or you collapse it, a thin strip with a chevron remains. If even the strip does not fit, as with a full-screen window, nothing is shown.

Choose a session from the menu in the pane. The other option, "Follow the window title", shows the session whose name matches the window title exactly.

The menu bar item sets the side, adds or removes apps the pane sits beside (for example a terminal where you run Codex), asks for Accessibility, and quits.

The same settings work from a shell:

```sh
W=~/Applications/wingman-af.app/Contents/MacOS/wingman-af

$W --sessions
$W --prompts "Example task"
$W --pin "Example task"
$W --follow-title
$W --side left
$W --apps add com.apple.Terminal
$W --apps list
$W --apps remove com.apple.Terminal
```

- `--sessions` lists each named session as its id, then its name.
- `--prompts` prints the prompts of one session, given by name or id.
- `--pin` shows that session in the pane. `--follow-title` goes back to following the window title.
- `--side` takes `auto`, `left` or `right`.

For a made-up session, `--prompts "Example task"` prints:

```text
session 00000000-0000-4000-8000-000000000001 prompts 2
- add a health check endpoint
- now write a test for it
```

If Codex keeps its files somewhere else, pass the folder when you start the app, and `export CODEX_HOME=/path/to/codex` before using the commands above:

```sh
open --env CODEX_HOME=/path/to/codex ~/Applications/wingman-af.app
```

### Permissions

- With one window open in the followed app, no permission is needed to place the pane.
- With two or more windows, wingman-af needs Accessibility to tell which one has focus. Without it the pane hides rather than guess.
- Following the window title also needs the title to be readable, which in practice means granting Accessibility. Choosing a session by hand does not.

## How it works

- Window positions come from the macOS window list. The focused window and its title come from Accessibility, when granted.
- Session names come from `session_index.jsonl`. When a session has been renamed, the latest name counts. A name shared by two sessions is refused; use the id.
- Prompts come from the files under `sessions/` whose names contain the session id. Only user messages that Codex marks `user.text` are listed, so added context is left out.
- Codex files are only read. The app has no network code.
- Settings are kept in `~/Library/Application Support/wingman-af/settings.json`, readable only by you. `WINGMAN_STATE_DIR` overrides the folder.

## Test

```sh
./test.sh
```

It compiles into a temporary folder, checks the layout and window selection rules, then runs the command line against made-up session files. It opens no window and does not touch your Codex folder or settings.

`$W --render-preview "Example task" DIR` draws the real pane and strip to PNG files without putting them on screen. The picture at the top is made from them, with made-up prompts and a drawn stand-in for the Codex window.

## Uninstall

Quit from the menu bar item, then:

```sh
tccutil reset Accessibility io.github.alex-foster-personal.wingman-af
rm -rf ~/Applications/wingman-af.app
rm -rf ~/Library/Application\ Support/wingman-af
```

The first line is only needed if you granted Accessibility. Run it while the app is still installed, so macOS can find it by its id.

## Known gaps

- The pane, the strip and the menu bar item have not been checked on screen. The tests cover the layout arithmetic, window selection, session reading and the command line.
- The Codex file format is not a public interface. It can change in any release, and the `user.text` mark has been checked against sessions written by Codex 0.177 to 0.179 in the desktop app only, not the command line tool. If it is missing, the pane says no prompts were found.
- It is not confirmed that the Codex window title equals the session name. If following the title finds nothing, choose the session by hand.
- Archived sessions and compressed transcript files are not read.
- The list does not update while you type new prompts. Press the reload button.
- The menu in the pane shows the 30 most recently named sessions. Use `--pin` for older ones. Unnamed sessions can only be chosen by id.
- Only the followed window is avoided. The pane can cover other windows, including another window of the same app.
- macOS may ask for Accessibility again after a rebuild, because the signature changes.
- Built and tested on Apple silicon with a current toolchain. macOS 14 itself and Intel Macs have not been tried.

## Licence

Apache-2.0. Copyright 2026 Alex Foster. See [LICENSE](LICENSE).
