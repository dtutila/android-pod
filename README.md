# android-dev-pod

Arch Linux container image for Android development over SSH. Ships JDK 17,
Android SDK (command-line tools + platform-tools + build-tools), Gradle, Kotlin,
Node.js / Python / pnpm via asdf, plus GitHub CLI and a handful of AI CLIs.

All Arch packages come from the official `core`/`extra` repositories. The
Android SDK itself is pulled from Google's official distribution at
`dl.google.com/android/repository`.

## Build

    cd /home/dtutila/src/personal/android-dev-pod
    podman build -t android-dev .

## Create persistent volume & start

    podman volume create android-dev-home

    podman run -d \
      --name android-dev \
      --restart=unless-stopped \
      -p 2223:22 \
      -v android-dev-home:/home/android \
      android-dev

`-v android-dev-home:/home/android` — podman seeds the empty named volume from
the image on first run, so the Android SDK, asdf, oh-my-zsh, node_modules, and
zsh history all persist. `--restart=unless-stopped` brings the container back
after host reboot.

## Seed your SSH public key (one time, first boot only)

    podman exec -i android-dev tee -a /home/android/.ssh/authorized_keys \
        < ~/.ssh/id_ed25519.pub

    podman exec android-dev chown android:android /home/android/.ssh/authorized_keys
    podman exec android-dev chmod 600 /home/android/.ssh/authorized_keys

Use `~/.ssh/id_rsa.pub` if you don't have an ed25519 key. Generate one with
`ssh-keygen -t ed25519` if needed.

## Connect

    ssh -p 2223 android@localhost

First connection will prompt you to accept the host key. Password auth is
disabled — key only.

## What's inside

- **JDK 17** (`jdk17-openjdk`, from `extra`) — matches current Android Gradle
  Plugin requirements.
- **Android tooling** (`android-tools`, `android-udev`, from `extra`) — adb,
  fastboot, udev rules for device access.
- **Build tooling** (`gradle`, `kotlin`, from `extra`).
- **Android SDK** installed to `/home/android/Android/Sdk` via the official
  Google command-line tools: `platform-tools`, `platforms;android-34`,
  `build-tools;34.0.0`, `cmdline-tools;latest`. Licenses are pre-accepted.
- **GitHub CLI** (`github-cli`, from `extra`) — `gh` for PRs, issues, releases.
- **Language runtimes via asdf** — latest Node.js, Python, pnpm.
- **AI CLIs** — Claude Code, OpenAI Codex, Gemini CLI, Kimi CLI.

Environment variables set image-wide: `JAVA_HOME`, `ANDROID_HOME`,
`ANDROID_SDK_ROOT`, with SDK tool directories prepended to `PATH`.

## Installing extra SDK packages

From inside the container:

    sdkmanager "platforms;android-35" "build-tools;35.0.0"
    sdkmanager --list   # browse everything available

## Lifecycle cheatsheet

- Stop / start: `podman stop android-dev` / `podman start android-dev` — volume
  survives.
- Rebuild image: `podman build -t android-dev .` then `podman rm -f android-dev`
  and re-run — volume still survives (home dir preserved). Host keys will
  regenerate, so you'll need `ssh-keygen -R "[localhost]:2222"` once to clear
  the stale fingerprint.
- Drop a shell without SSH: `podman exec -it -u android android-dev zsh -l`.
- Inspect home from host: `podman unshare ls ~/.local/share/containers/storage/volumes/android-dev-home/_data`
  (files are owned by subuids, so `podman unshare` gives you the remapped view).
- Nuke everything: `podman rm -f android-dev && podman volume rm android-dev-home`.

## Using physical devices (adb)

`adb` inside the container will not see USB devices by default — rootless
podman has no access to the host's `/dev/bus/usb`. Options:

- Run `adb` on the host, expose it over TCP with `adb -a nodaemon server start`,
  and point the container at it with `ADB_SERVER_SOCKET=tcp:host.containers.internal:5037`.
- Or run the container with `--privileged --device /dev/bus/usb` if you need
  direct USB access (trades isolation for convenience).

## Notes

- `sshd` runs as container-root; it spawns your login shell as `android` on
  auth. Your `USER android` + zsh + asdf + Android SDK setup all apply to the
  SSH session.
- Port 2222 avoids the privileged-port complications on the host; container-side
  listens on 22.
- If you prefer port 22 on the host: `-p 22:22` works for rootful podman, but
  rootless needs either `sudo sysctl net.ipv4.ip_unprivileged_port_start=22` on
  the host or running podman as root.
- Host keys are ephemeral (stored in the container layer, not the volume). If
  you want stable host keys across rebuilds, add `-v android-dev-sshd:/etc/ssh`
  to the run command and create the `android-dev-sshd` volume first.
