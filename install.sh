#!/bin/zsh

# ============================================================
# Ghostty Superstart Installer
# ============================================================

# Stop at the first failed step instead of carrying on to "setup complete".
set -e

# The config files sit next to this script, so work from there.
cd "$(dirname "$0")"

# Flags
SKIP_ZSH=false
SKIP_GHOSTTY=false
SKIP_VSCODE=false
SKIP_P10K=false

for arg in "$@"; do
  case $arg in
    --skip-zsh) SKIP_ZSH=true ;;
    --skip-ghostty) SKIP_GHOSTTY=true ;;
    --skip-vscode) SKIP_VSCODE=true ;;
    --skip-p10k) SKIP_P10K=true ;;
    *) echo "Unknown option: $arg"; exit 1 ;;
  esac
done

# Copy $1 over $2. If $2 already exists with different content, keep a
# timestamped backup next to it first, so re-runs never overwrite a backup.
install_file() {
  if [ -f "$2" ]; then
    if cmp -s "$1" "$2"; then
      echo "Already up to date: $2"
      return
    fi
    BACKUP_FILE="$2.bak.$(date +%Y%m%d-%H%M%S)"
    cp -p "$2" "$BACKUP_FILE"
    echo "Backed up existing file to $BACKUP_FILE"
  fi
  cp "$1" "$2"
}

install_checkout() {
  local url="$1" directory="$2" marker="$3"
  if [ -f "$directory/$marker" ]; then
    return
  fi
  if [ -e "$directory" ] || [ -L "$directory" ]; then
    printf 'Expected %s in %s. Move that path aside to keep its contents, then run the installer again.\n' "$marker" "$directory" >&2
    return 1
  fi
  git clone --depth=1 "$url" "$directory"
}

# Homebrew may be installed but not on PATH yet, which is common on a new Mac.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if ! command -v brew >/dev/null; then
  echo "Homebrew is required. Install it from https://brew.sh and run this again."
  exit 1
fi

echo "Running Brew Bundle..."
if brew bundle --no-upgrade --verbose; then
  echo "Brew bundle completed successfully."
else
  echo "Some Brewfile items failed (details above). Continuing anyway..."
fi

# ───────────────────────────────
# Zsh Config (create/overwrite)
# ───────────────────────────────
if [ "$SKIP_ZSH" = false ]; then
  # zshrc loads both of these, so they have to be in place before it is.
  OMZ_DIR="$HOME/.oh-my-zsh"
  P10K_DIR="$OMZ_DIR/custom/themes/powerlevel10k"
  install_checkout https://github.com/ohmyzsh/ohmyzsh.git "$OMZ_DIR" oh-my-zsh.sh
  install_checkout https://github.com/romkatv/powerlevel10k.git "$P10K_DIR" powerlevel10k.zsh-theme

  echo "Installing Zsh configuration..."
  if [ -f "./zshrc" ]; then
    install_file ./zshrc "$HOME/.zshrc"
  elif [ -f "./.zshrc" ]; then
    install_file ./.zshrc "$HOME/.zshrc"
  else
    echo "Warning: no zshrc file found in repo."
  fi
else
  echo "Skipping Zsh setup (--skip-zsh)."
fi

# ───────────────────────────────
# Powerlevel10k Config (create/overwrite)
# ───────────────────────────────
if [ "$SKIP_P10K" = true ]; then
  echo "Skipping Powerlevel10k setup (--skip-p10k)."
else
  echo "Installing Powerlevel10k configuration..."
  install_file ./p10k.zsh "$HOME/.p10k.zsh"
fi

# ───────────────────────────────
# Ghostty Config (prepend)
# ───────────────────────────────
if [ "$SKIP_GHOSTTY" = false ]; then
  GHOSTTY_DIR="$HOME/Library/Application Support/com.mitchellh.ghostty"
  GHOSTTY_FILE="$GHOSTTY_DIR/config"
  mkdir -p "$GHOSTTY_DIR"

  if [ -f "$GHOSTTY_FILE" ]; then
    if grep -q "Ghostty Settings" "$GHOSTTY_FILE"; then
      echo "Ghostty config already includes header — skipping prepend."
    else
      echo "Prepending Ghostty config..."
      TMP_FILE=$(mktemp)
      cat ./ghostty-config.txt "$GHOSTTY_FILE" > "$TMP_FILE"
      install_file "$TMP_FILE" "$GHOSTTY_FILE"
      rm "$TMP_FILE"
    fi
  else
    echo "Installing new Ghostty config..."
    cp ./ghostty-config.txt "$GHOSTTY_FILE"
  fi
else
  echo "Skipping Ghostty setup (--skip-ghostty)."
fi

# ───────────────────────────────
# VS Code Config (add missing settings)
# ───────────────────────────────
if [ "$SKIP_VSCODE" = false ]; then
  VSCODE_DIR="$HOME/Library/Application Support/Code/User"
  VSCODE_FILE="$VSCODE_DIR/settings.json"
  VSCODE_SOURCE="./vscode-settings.txt"
  mkdir -p "$VSCODE_DIR"

  if [ -s "$VSCODE_FILE" ]; then
    echo "Adding missing VS Code settings..."
    TMP_FILE=$(mktemp)
    if python3 ./merge-vscode-settings.py "$VSCODE_SOURCE" "$VSCODE_FILE" > "$TMP_FILE"; then
      install_file "$TMP_FILE" "$VSCODE_FILE"
    else
      echo "Warning: VS Code settings were left unchanged. You can copy them in by hand from vscode-settings.txt."
    fi
    rm "$TMP_FILE"
  else
    echo "Installing new VS Code settings..."
    cp "$VSCODE_SOURCE" "$VSCODE_FILE"
  fi
else
  echo "Skipping VS Code setup (--skip-vscode)."
fi

echo "✅ Ghostty Superstart setup complete. Open a new Ghostty window to see it."
