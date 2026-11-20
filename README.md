# Lemingue for Ubuntu Touch

A native, low-memory Lemmy client for Ubuntu Touch. Built with QML and the
Lomiri UI toolkit, packaged as a click with [Clickable](https://clickable-ut.dev).

The repository currently contains the project skeleton only: a buildable app
that opens a single "Lemingue" page. The Lemmy integration is the next step.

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
lemingue.apparmor    # AppArmor policy (networking only)
lemingue.desktop      # launcher entry (qmlscene qml/Main.qml)
qml/Main.qml          # application entry point
assets/logo.svg       # app icon and splash image
```

Everything under `qml/` is loaded from the installed package at runtime; no
QML resource compilation is involved.

## Notes

- `manifest.json.in` uses the placeholder app id `lemingue.ut` and a placeholder
  maintainer. Change both before publishing, and keep
  `MainView.applicationName` in `qml/Main.qml` in sync.
- The AppArmor `policy_version` is `2404.1` to match the 24.04 framework. If
  you build for 20.04, set `framework: ubuntu-sdk-20.04` in `clickable.yaml`
  and `policy_version` to `20.04`.
- The network is currently the only privileged capability the app needs.
