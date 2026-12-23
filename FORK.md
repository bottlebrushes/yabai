# bottlebrushes/yabai

A fork of [asmvik/yabai](https://github.com/asmvik/yabai) that tracks upstream `master` and carries these patches:

- **Re-tile when a window is hidden or shown without being destroyed** (macOS 27). Applications that hide a window instead of closing it, or close it while they keep running, left a gap until the next space change. yabai now listens for window-server events 815 and 816 and re-validates the visible space. Reported upstream as [asmvik/yabai#2857](https://github.com/asmvik/yabai/issues/2857).
- **Don't crash on window titles that aren't valid UTF-16.** A title cut in the middle of an emoji or other surrogate pair (Firefox does this for long tab titles) made the string conversion return NULL, and the next `yabai -m query --windows` crashed. yabai then restarted every few seconds and re-applied its rules each time. Unpaired surrogates are now replaced with U+FFFD.
- **Don't freeze while a busy application creates windows.** yabai asked the application for the window id of every element it created, on the thread that also runs commands, waiting up to a second for each. Firefox often doesn't answer while it is being activated, so switching to it froze yabai for about 6 seconds and commands sent meanwhile were late or lost. The lookup now runs on a background queue.
- `SIGN_IDENTITY` makefile variable, so releases can be signed with a different identity than `yabai-cert`.
- `make app` wraps the binary in `yabai.app`, so macOS keeps its Accessibility approval across upgrades.

## Install

```sh
brew install bottlebrushes/formulae/yabai
yabai --start-service
```

Releases are an app bundle signed with a local self-signed identity, so macOS asks for Accessibility once and keeps the approval across upgrades. Up to `v7.1.25-bb.3` they were a bare binary, which macOS approves by path: every version needed approving again, and yabai quit at the next login until it was.

## Release

`scripts/release-fork.sh` merges upstream `master`, builds and signs, publishes `v<version>-bb.<n>` here, and updates the formula in [bottlebrushes/homebrew-formulae](https://github.com/bottlebrushes/homebrew-formulae). Remotes: `origin` is this fork, `upstream` is asmvik/yabai.
