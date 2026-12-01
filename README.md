# Lemingue for Ubuntu Touch

A native, low-memory Lemmy client for Ubuntu Touch. Built with QML and the
Lomiri UI toolkit, packaged as a click with [Clickable](https://clickable-ut.dev).

On launch Lemingue opens the default account when one is saved, otherwise it
shows onboarding: enter an instance and log in, or pick one of the popular
instances. Accounts are stored locally (instance, username, token).

The account view shows the hot posts from your subscribed communities: title,
an optional description, community and author, score and comment count, with
upvote/downvote buttons. Refresh and sign out are in the header. Tapping the
comments count opens the post's comments in the app: the post title and body
with its vote buttons, then the top comments as an indented thread with their
own vote buttons.
Post and comment bodies render as Markdown (emphasis, links, lists, quotes,
code and images); wide images are scaled to the available width. Feed rows keep
a short plain-text preview so the list stays fast. Article links still open in
the browser.

The header search action opens the community screen. With an empty search box
it lists your current subscriptions; typing searches communities by name. Each
row shows the community, its instance and subscriber count, with a button to
subscribe, unsubscribe, or a disabled pending state while a remote
subscription is being accepted. Tapping a row opens the community preview:
its sidebar (description, moderators, subscriber and post counts, subscribe
button) above the community's hot posts. Community names in feed rows also open
that preview.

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
qml/core/accounts.js  # account parsing/lookup and the popular instance list
qml/core/posts.js     # maps PostView data to feed items
qml/core/comments.js  # maps CommentView data and builds the comment thread
qml/core/communities.js # maps CommunityView data for search and subscriptions
qml/core/markdown.js  # image sizing and plain-text previews for Markdown
qml/components/       # shared UI pieces (VoteButtons, MarkdownLabel, PostListItem)
qml/pages/            # OnboardingPage, LoginPage, HomePage, CommentsPage, SearchPage, CommunityPage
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
node --test tests/
```

## Notes

- `manifest.json.in` uses the placeholder app id `lemingue.ut` and a placeholder
  maintainer. Change both before publishing, and keep
  `MainView.applicationName` in `qml/Main.qml` in sync.
- The AppArmor `policy_version` is `2404.1` to match the 24.04 framework. If
  you build for 20.04, set `framework: ubuntu-sdk-20.04` in `clickable.yaml`
  and `policy_version` to `20.04`.
- The network is currently the only privileged capability the app needs.
