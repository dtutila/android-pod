FROM docker.io/library/archlinux:latest

ARG USERNAME=android
ARG USER_UID=1000
ARG USER_GID=1000

ENV LANG=en_US.UTF-8 \
    LC_ALL=en_US.UTF-8 \
    TERM=xterm-256color \
    JAVA_HOME=/usr/lib/jvm/java-17-openjdk \
    ANDROID_HOME=/home/android/Android/Sdk \
    ANDROID_SDK_ROOT=/home/android/Android/Sdk

# ─── System packages (all from official Arch repos: core / extra) ─────────────
RUN pacman -Sy --noconfirm archlinux-keyring \
    && pacman -Syu --noconfirm --needed \
        base-devel \
        git curl wget unzip tar gzip which rsync \
        openssh ca-certificates gnupg sudo \
        zsh neovim tmux lazygit \
        github-cli \
        fzf ripgrep fd bat jq yq tree htop less man-db man-pages \
        ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols ttf-nerd-fonts-symbols-mono \
        openssl zlib xz tk sqlite libffi bzip2 readline ncurses gdbm \
        glibc-locales \
        jdk17-openjdk \
        android-tools android-udev \
        gradle kotlin \
    && sed -i 's/^#\(en_US.UTF-8\)/\1/' /etc/locale.gen \
    && locale-gen \
    && pacman -Scc --noconfirm \
    && rm -rf /var/cache/pacman/pkg/* /tmp/*

# ─── Non-root user ────────────────────────────────────────────────────────────
RUN groupadd -g ${USER_GID} ${USERNAME} \
    && useradd -m -u ${USER_UID} -g ${USER_GID} -s /usr/bin/zsh ${USERNAME} \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/${USERNAME} \
    && chmod 0440 /etc/sudoers.d/${USERNAME} \
    && install -d -m 700 -o ${USERNAME} -g ${USERNAME} /home/${USERNAME}/.ssh \
    && install -m 600 -o ${USERNAME} -g ${USERNAME} /dev/null /home/${USERNAME}/.ssh/authorized_keys

# ─── Run setup as the unprivileged user ───────────────────────────────────────
USER ${USERNAME}
WORKDIR /home/${USERNAME}

COPY --chown=${USERNAME}:${USERNAME} setup.sh /home/${USERNAME}/setup.sh
RUN chmod +x /home/${USERNAME}/setup.sh \
    && /home/${USERNAME}/setup.sh \
    && rm /home/${USERNAME}/setup.sh

ENV PATH="/home/${USERNAME}/.local/bin:/home/${USERNAME}/.asdf/shims:${ANDROID_HOME}/cmdline-tools/latest/bin:${ANDROID_HOME}/platform-tools:${ANDROID_HOME}/emulator:${PATH}"

# ─── sshd ─────────────────────────────────────────────────────────────────────
USER root
WORKDIR /

RUN printf '%s\n' \
    'PermitRootLogin no' \
    'PasswordAuthentication no' \
    'ChallengeResponseAuthentication no' \
    'KbdInteractiveAuthentication no' \
    'UsePAM yes' \
    'PubkeyAuthentication yes' \
    'AllowUsers android' \
    'AcceptEnv LANG LC_* TERM COLORTERM' \
    'X11Forwarding no' \
    'PrintMotd no' \
    'Subsystem sftp /usr/lib/ssh/sftp-server' \
    > /etc/ssh/sshd_config

COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 22

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/usr/bin/sshd", "-D", "-e"]
