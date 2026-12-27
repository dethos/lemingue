# Lemingue for Ubuntu Touch

<a href="https://open-store.io/app/lemingue.gv-ut/"><img src="assets/openStore.svg" width="182" height="56" alt="Download on OpenStore"></a>

A native, low-memory Lemmy client for Ubuntu Touch. Built with QML and the
Lomiri UI toolkit, packaged as a click with [Clickable](https://clickable-ut.dev).

This is a small test project, [part of my experiments using alternative linux mobile OSs](https://blog.ovalerio.net/archives/3359) to explore the experience of building an app for this system. An important disclaimer is that the current development makes use of AI.

## Requirements

- Ubuntu (or another Linux) machine with Docker
- `adb`, `git`, `python3`, `pipx`
- Clickable 8.8 or newer
- An Ubuntu Touch device in **developer mode** with **ADB enabled**

## Install the toolchain

```sh
sudo apt install docker.io adb git python3 pipx python3-setuptools
pipx install clickable-ut
echo 'export PATH="$PATH:$HOME/.local/bin"' >> ~/.bashrc   # then reopen the shell
```

Make sure Docker works for your user (or run Clickable with `sudo`):

```sh
sudo usermod -aG docker "$USER"
```

Clickable runs builds inside Docker containers; the first build downloads the
Ubuntu Touch 24.04 image and takes a while.

## Build and install on a device

1. On the phone: open **System Settings → About → Developer Mode** and enable
   it, then enable **ADB** / USB debugging.
2. Connect the phone over USB and accept the debugging prompt on the device.
3. Check that it is visible:

   ```sh
   clickable devices
   ```

4. From the repository root, build, package, and install:

   ```sh
   clickable
   ```

   The default command compiles the click and installs it on the connected
   device. Useful follow-ups:

   ```sh
   clickable launch     # start the app
   clickable logs       # follow app output
   clickable build      # build only
   clickable install    # install the last build
   clickable review     # run the click reviewers
   ```

5. The app appears in the app drawer as **Lemingue**.

For a faster edit/run loop, `clickable desktop` runs the app on your computer.
It is handy for layout work, but always check touch behaviour and design on the
device.

## Project layout

```
clickable.yaml        # Clickable build/package configuration
CMakeLists.txt        # installs the click package contents
manifest.json.in      # click manifest (name, hooks, framework)
lemingue.apparmor     # AppArmor policy (networking only)
lemingue.desktop      # launcher entry (qmlscene qml/Main.qml)
qml/Main.qml          # entry point: account routing, shared app state
qml/core/api.js       # Lemmy HTTP client (login, feed, comments, votes, URLs)
qml/core/accounts.js  # account parsing, add/remove and the popular instance list
qml/core/posts.js     # maps PostView data to feed items
qml/core/comments.js  # maps CommentView data and builds the comment thread
qml/core/communities.js # maps CommunityView data for search and subscriptions
qml/core/users.js     # maps user profiles and merges recent activity
qml/core/inbox.js     # merges replies, mentions and private messages
qml/core/markdown.js  # image sizing and plain-text previews for Markdown
qml/components/       # shared UI pieces (VoteButtons, MarkdownLabel, PostListItem, InboxListItem, ActivityListItem)
qml/pages/            # onboarding, login, accounts, home, comments, search, community, profile, submit, inbox
assets/logo.svg       # packaged app icon and splash image
tests/                # Node tests for the JS core
```

Everything under `qml/` is loaded from the installed package at runtime; no
QML resource compilation is involved.

## Security

Ubuntu Touch does not currently give confined apps access to a Secret
Service/keyring: there is no libsecret/QtKeychain backend available, and the
AppArmor policy groups expose no such permission. AppArmor confinement is
therefore the boundary. Lemingue keeps the session token only in its own
confined settings file, never logs it or puts it in a URL, stores no password,
and removes the token on sign-out.

Instance addresses are validated before use. Remote instances must be HTTPS;
plain HTTP is accepted only for loopback addresses during development, so a
token cannot be sent unencrypted over the network. Authenticated requests send
the token in the `Authorization: Bearer` header (Lemmy 0.19 and newer); it is
never put in a URL.

Encryption at rest beyond app confinement is a device feature: Ubuntu Touch
24.04 supports opt-in fscrypt home encryption, which protects app data while
the device is powered off. Without it, an attacker with root or physical access
can read any app's data; app-level measures cannot change that.

## Tests

The non-UI logic is plain JavaScript and is tested with Node:

```sh
node --test tests/*.test.js
```

## Development checks

Install the development tooling once:

```sh
npm ci
sudo apt install qtdeclarative5-dev-tools qml-module-qtquick2 \
    qml-module-qt-labs-settings qml-module-lomiri-components
```

Then run the same checks as CI before pushing:

```sh
npm test           # Node tests for qml/core
npm run lint       # ESLint for the JS modules and tests
npm run lint:qml   # qmllint syntax/static checks for qml/**/*.qml
npm run lint:all   # both linters
npm run audit      # npm audit for known vulnerable dependencies
```

QML imports such as `Lomiri.Components` are resolved from the installed QML
modules. `npm run lint:qml` treats any `qmllint` output as failure, including
import warnings, so a missing module fails the check instead of silently
passing. Run `clickable desktop` for a real UI check.

GitHub Actions (`.github/workflows/ci.yml`) runs these checks on every push and
pull request, plus CodeQL and a `clickable build` in the official Ubuntu Touch
24.04 CI image.

## Notes

- The published app id is `lemingue.gv-ut`, set in `manifest.json.in` and
  `MainView.applicationName` in `qml/Main.qml`. Keep the two in sync; OpenStore
  rejects packages where they differ.
- The AppArmor `policy_version` is `2404.1` to match the 24.04 framework. If
  you build for 20.04, set `framework: ubuntu-sdk-20.04` in `clickable.yaml`
  and `policy_version` to `20.04`.
- The network is currently the only privileged capability the app needs.
