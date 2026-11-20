# AGENTS.md

Working notes for AI coding agents on this project. Keep this file current when
decisions change.

## Requirements

- Lemingue is a native Lemmy client for Ubuntu Touch.
- Fast and native, with a low memory footprint.
- Keep it simple and practical: solve the current step, do not add speculative
  features, options, or abstractions.
- Follow Ubuntu Touch design guidelines and use the Lomiri toolkit.
- Reuse native/Ubuntu Touch facilities instead of reimplementing them.

## Stack

- QML (Qt 5.15) + `Lomiri.Components 1.3` for the UI.
- JavaScript for non-UI logic. No Python or C++ runtime unless a concrete
  feature cannot be done otherwise; ask before adding one.
- CMake + Clickable, builder `pure-qml-cmake`.
- Lemmy HTTP API v3 (JSON over HTTPS). Lemmy 1.0 still serves v3 through a
  compatibility wrapper.

## Rules

- Use Lomiri components (`MainView`, `Page`, `PageHeader`, `ListItem`, ...)
  for UI. Do not introduce QtQuick.Controls or third-party UI kits.
- Do not add dependencies or new runtimes without explicit approval.
- Keep non-UI logic (network, storage, formatting) in plain JS modules, not
  inside QML pages, so it stays testable.
- Add a small Node test (`node --test`) for non-trivial logic; QML-only changes
  need a manual check on a device or `clickable desktop`.
- Keep changes small and reviewable. Work one step at a time.
- Never commit build artifacts (`build/`, `.clickable/`, `*.click`) or secrets.
- Update `README.md` when build, packaging, or run instructions change.

## Performance guardrails

- Prefer `ListView` with lightweight delegates over `Repeater` for long lists.
- Do not load full-size images into memory when a thumbnail will do.
- No WebView, no bundled web framework.

## Commands

```sh
clickable            # build + install on the connected device
clickable launch     # start the app
clickable logs       # follow app output
clickable desktop    # run on the desktop for quick iteration
clickable build      # build only
```
