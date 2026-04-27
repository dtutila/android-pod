#!/usr/bin/env bash
set -euo pipefail

echo "🚀 Setting up development environment..."

# ─── Oh My Zsh ────────────────────────────────────────────────────────────────
if [ ! -d "$HOME/.oh-my-zsh" ]; then
    echo "📦 Installing Oh My Zsh..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended

    sed -i 's/ZSH_THEME=".*"/ZSH_THEME="robbyrussell"/' "$HOME/.zshrc"
    sed -i 's/plugins=(git)/plugins=(git docker kubectl python node npm gradle)/' "$HOME/.zshrc"
else
    echo "ℹ️  Oh My Zsh already installed"
fi

# ─── asdf (pre-compiled binary) ───────────────────────────────────────────────
ASDF_VERSION="v0.18.1"
ASDF_BIN_DIR="$HOME/.local/bin"
ASDF_DATA_DIR="${ASDF_DATA_DIR:-$HOME/.asdf}"

mkdir -p "$ASDF_BIN_DIR"

if ! command -v asdf &>/dev/null; then
    echo "📦 Installing asdf ${ASDF_VERSION}..."
    ARCH=$(uname -m)
    case "$ARCH" in
        x86_64)  ARCH="amd64" ;;
        aarch64) ARCH="arm64" ;;
        *) echo "❌ Unsupported architecture: $ARCH"; exit 1 ;;
    esac

    TMP=$(mktemp -d)
    curl -fsSL "https://github.com/asdf-vm/asdf/releases/download/${ASDF_VERSION}/asdf-${ASDF_VERSION}-linux-${ARCH}.tar.gz" \
        -o "$TMP/asdf.tar.gz"
    tar -xzf "$TMP/asdf.tar.gz" -C "$TMP"
    mv "$TMP/asdf" "$ASDF_BIN_DIR/asdf"
    chmod +x "$ASDF_BIN_DIR/asdf"
    rm -rf "$TMP"
    echo "✅ asdf installed at $ASDF_BIN_DIR/asdf"
else
    echo "ℹ️  asdf already installed"
fi

export PATH="$ASDF_BIN_DIR:$ASDF_DATA_DIR/shims:$PATH"

if ! grep -q '# asdf configuration' "$HOME/.zshrc" 2>/dev/null; then
    echo "⚙️  Configuring asdf in .zshrc..."
    cat >> "$HOME/.zshrc" <<'ASDF_CONFIG_EOF'

# asdf configuration
export ASDF_DATA_DIR="${ASDF_DATA_DIR:-$HOME/.asdf}"
export PATH="$HOME/.local/bin:$ASDF_DATA_DIR/shims:$PATH"

if [ -d "$ASDF_DATA_DIR/completions" ]; then
    fpath=($ASDF_DATA_DIR/completions $fpath)
    autoload -Uz compinit && compinit
fi
ASDF_CONFIG_EOF
fi

mkdir -p "$ASDF_DATA_DIR/completions"
asdf completion zsh > "$ASDF_DATA_DIR/completions/_asdf" 2>/dev/null || true

echo "✅ asdf ready: $(asdf --version)"

# ─── asdf plugins ─────────────────────────────────────────────────────────────
echo "📦 Adding asdf plugins..."
asdf plugin add nodejs https://github.com/asdf-vm/asdf-nodejs.git || true
asdf plugin add python https://github.com/asdf-community/asdf-python.git || true
asdf plugin add pnpm   https://github.com/jonathanmorley/asdf-pnpm.git || true

# ─── Python ───────────────────────────────────────────────────────────────────
echo "📥 Installing latest Python..."
LATEST_PYTHON=$(asdf latest python)
asdf install python "$LATEST_PYTHON"
asdf set --home python "$LATEST_PYTHON"
echo "✅ Python $LATEST_PYTHON"

# ─── Node.js ──────────────────────────────────────────────────────────────────
echo "📥 Installing latest Node.js..."
if [ -f "$ASDF_DATA_DIR/plugins/nodejs/bin/import-release-team-keyring" ]; then
    bash "$ASDF_DATA_DIR/plugins/nodejs/bin/import-release-team-keyring" || true
fi
LATEST_NODE=$(asdf latest nodejs)
asdf install nodejs "$LATEST_NODE"
asdf set --home nodejs "$LATEST_NODE"
echo "✅ Node.js $LATEST_NODE"

# ─── pnpm ─────────────────────────────────────────────────────────────────────
echo "📥 Installing latest pnpm..."
LATEST_PNPM=$(asdf latest pnpm)
asdf install pnpm "$LATEST_PNPM"
asdf set --home pnpm "$LATEST_PNPM"
echo "✅ pnpm $LATEST_PNPM"

asdf reshim

# ─── Android SDK (official Google command-line tools) ─────────────────────────
# Source: https://developer.android.com/studio#command-line-tools-only
# Arch [extra] ships android-tools / android-udev / gradle / kotlin / jdk17-openjdk.
# The SDK (platform-tools, build-tools, platforms, emulator images) is not in
# the Arch repos, so we pull it straight from Google's official distribution.
echo "📥 Installing Android SDK command-line tools..."

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
CMDLINE_TOOLS_VERSION="11076708"  # commandlinetools 11.0
CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip"

if [ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]; then
    mkdir -p "$ANDROID_HOME/cmdline-tools"
    TMP=$(mktemp -d)
    curl -fsSL "$CMDLINE_TOOLS_URL" -o "$TMP/cmdline-tools.zip"
    unzip -q "$TMP/cmdline-tools.zip" -d "$TMP"
    rm -rf "$ANDROID_HOME/cmdline-tools/latest"
    mv "$TMP/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
    rm -rf "$TMP"
    echo "✅ Android command-line tools installed at $ANDROID_HOME/cmdline-tools/latest"
else
    echo "ℹ️  Android command-line tools already installed"
fi

export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk}"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

echo "📦 Accepting SDK licenses & installing core packages..."
yes | sdkmanager --licenses >/dev/null 2>&1 || true
sdkmanager --install \
    "platform-tools" \
    "platforms;android-34" \
    "build-tools;34.0.0" \
    "cmdline-tools;latest"

if ! grep -q '# android sdk configuration' "$HOME/.zshrc" 2>/dev/null; then
    echo "⚙️  Configuring Android SDK in .zshrc..."
    cat >> "$HOME/.zshrc" <<'ANDROID_CONFIG_EOF'

# android sdk configuration
export JAVA_HOME="/usr/lib/jvm/java-17-openjdk"
export ANDROID_HOME="$HOME/Android/Sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export PATH="$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"
ANDROID_CONFIG_EOF
fi

echo "✅ Android SDK ready"

# ─── AI CLI tools ─────────────────────────────────────────────────────────────
echo "📦 Installing AI CLI tools..."

npm install -g \
    @openai/codex \
    @google/gemini-cli

# Claude Code — official installer.
echo "📥 Installing Claude Code..."
curl -fsSL https://claude.ai/install.sh | bash

# Kimi CLI — official installer (installs uv, then `uv tool install kimi-cli`).
echo "📥 Installing Kimi CLI..."
curl -LsSf https://code.kimi.com/install.sh | bash

asdf reshim

# ─── Summary ──────────────────────────────────────────────────────────────────
echo ""
echo "🔍 Installed tools:"
asdf current || true
for cmd in node python pnpm claude codex gemini kimi java javac kotlin gradle adb sdkmanager gh; do
    if command -v "$cmd" &>/dev/null; then
        echo "  ✅ $cmd: $(command -v "$cmd")"
    else
        echo "  ❌ $cmd: not found (may require shell reload)"
    fi
done

echo ""
echo "✅ Setup complete. Restart your shell or run 'source ~/.zshrc'."
