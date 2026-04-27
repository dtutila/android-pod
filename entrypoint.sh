#!/bin/sh
set -e

# Generate SSH host keys if they don't already exist (ephemeral per container).
ssh-keygen -A >/dev/null 2>&1 || true

# On first mount of a named volume onto /home/android, files from the image are
# seeded in — but if the volume was created separately the .ssh dir may be
# missing. Ensure it exists with correct perms every boot.
install -d -m 700 -o android -g android /home/android/.ssh
[ -f /home/android/.ssh/authorized_keys ] \
    || install -m 600 -o android -g android /dev/null /home/android/.ssh/authorized_keys
chmod 700 /home/android/.ssh
chmod 600 /home/android/.ssh/authorized_keys
chown -R android:android /home/android/.ssh

exec "$@"
