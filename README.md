# gyaku

Reverse mouse wheel scrolling on macOS while the trackpad keeps natural scrolling, built and managed with Nix. gyaku (逆) means "reverse".

## What it does

- Makes a scroll wheel scroll the classic way while natural scrolling stays on for the trackpad, or any other combination you set.
- Sets the direction for each kind of scrolling: wheel and continuous (trackpads and the Magic Mouse), vertically and horizontally.
- Leaves scrolling that other apps post untouched.
- Uses public APIs only, with no kernel or driver extension and no menu bar icon.

## How it works

- A `CGEventTap` at the session level, appended after the other taps, sees scroll wheel events only.
- `kCGScrollWheelEventIsContinuous` tells a wheel (0) from a trackpad or a Magic Mouse (1).
- `NSEvent.isDirectionInvertedFromDevice` tells, for each event, whether macOS already applied natural scrolling. So `natural` and `classic` mean that direction whatever the system setting is, and changing the system setting does not flip what you configured.
- To reverse an axis, gyaku negates its line, fixed-point and point deltas, writing the line delta first. Writing it makes macOS recompute the other two, so they are written after it to keep the fine values of smooth scrolling. This is the same order as [Scroll Reverser](https://github.com/pilotmoon/Scroll-Reverser).
- Events with a source process ID were posted by another process, not a device, and are passed on as they are.

The decision is in `GyakuCore`, which uses no Apple frameworks, so its tests run on Linux too. The event tap is in `Sources/gyaku`.

## Install with home-manager

```nix
{
  inputs.gyaku.url = "github:naitokosuke/gyaku";
  # home-manager.sharedModules = [ inputs.gyaku.homeManagerModules.default ];
}
```

```nix
programs.gyaku.enable = true;
```

The module only declares things; it runs no scripts of its own when you switch. It:

- adds gyaku to `home.packages`, so home-manager puts `gyaku.app` under `~/Applications/Home Manager Apps` with your other apps,
- starts the app in the Nix store at login with a launchd agent, which logs to `~/Library/Logs/gyaku.log`. A new build changes the agent, so home-manager restarts it,
- checks `settings` with `gyaku --check-config` when the configuration builds, and passes them to the agent by their store path, so a change restarts gyaku. With no `settings`, gyaku reads `~/.config/gyaku/config.json` if there is one.

### Accessibility

Allow gyaku in System Settings › Privacy & Security › Accessibility after the first switch. gyaku checks every second and starts as soon as it is allowed.

macOS ties the permission to the app's code signature. A Nix build is signed ad hoc, so its signature changes with every new build of gyaku and macOS asks again, as it does for other apps built with Nix. When that happens, remove the old gyaku from the list with the minus button and allow the new one. Changing `settings` does not rebuild the app and keeps the permission.

## Config

Set these in `programs.gyaku.settings`, or without the module in `~/.config/gyaku/config.json` (restart gyaku after editing it). Every field is optional:

```json
{
  "wheel": "classic",
  "continuous": "unchanged",
  "horizontal": "match",
  "diagnostics": false
}
```

- `wheel`: the direction of wheel scrolling: `natural`, `classic` or `unchanged`.
- `continuous`: the same for trackpads and the Magic Mouse.
- `horizontal`: `match` to follow the vertical setting of each kind of scrolling, or `natural`, `classic` or `unchanged` for both kinds.
- `diagnostics`: log one line per scroll event: whether it is continuous, whether macOS applied natural scrolling, the posting process ID, the point deltas and what gyaku did.

`unchanged` passes the event on as macOS sent it. The defaults are Scroll Reverser's defaults for a mouse and a trackpad.

Unknown fields are an error, so a typo is caught by `gyaku --check-config` instead of being ignored.

## Limits

- A Magic Mouse scrolls continuously, so it follows `continuous`, as a trackpad does. Telling them apart needs the private `CGEventCopyIOHIDEvent`, which gyaku does not use.
- Smooth scrolling that apps such as Logi Options+ post is left untouched, because another process posted it.
- There is no setting for a fixed number of lines per wheel notch; macOS's acceleration applies.

## Build and check

```sh
nix build            # result/Applications/gyaku.app (aarch64-darwin)
nix flake check      # core tests and module test (also on Linux)
nix fmt -- <files>   # nixfmt
```

CI runs `nix flake check` on Linux and builds the app on macOS.

## Status

The core, the macOS event tap and the home-manager module are written. The core and the module are tested on Linux; the app is built by CI on macOS. Still to check on a real Mac, with `"diagnostics": true`: a wheel mouse with natural scrolling on and off, trackpad scrolling and momentum, and Safari's and Terminal's smooth scrolling after reversal.
