#!/usr/bin/env bash
# Install helix with cargo. Choose a variant:
#   mainline - helix-editor/helix (master)
#   fork     - gj1118/helix (master)
#   steel    - mattwparas/helix (steel-event-system), Steel plugin system
#
# Usage: ./install-helix-fork.sh [mainline|fork|steel]   (no argument: interactive menu)
#
# All variants install the same `hx` binary into ~/.cargo/bin, so the last one
# installed wins. Each variant keeps its own checkout under ~/src.
#
# No cargo feature flag is needed for Cmd bindings: on macOS helix always uses the
# termina backend, and Cmd (Super) only reaches helix when the kitty keyboard protocol
# is on. Set `kitty-keyboard-protocol = "enabled"` under [editor] in config.toml
# (auto-detection can fail, e.g. under Zellij).
set -euo pipefail

HELIX_CONFIG_DIR="${HELIX_CONFIG_DIR:-$HOME/.config/helix}"
CARGO_HX="${CARGO_HOME:-$HOME/.cargo}/bin/hx"

info() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*"; }

# 0. Pick a variant
variant="${1:-}"
if [[ -z "$variant" ]]; then
  echo "Which helix do you want to install?"
  PS3="Choose 1-3: "
  select choice in "mainline (helix-editor/helix)" "fork (gj1118/helix)" "steel (mattwparas/helix, Steel plugins)"; do
    case "$REPLY" in
      1) variant=mainline; break ;;
      2) variant=fork; break ;;
      3) variant=steel; break ;;
      *) echo "Invalid choice" ;;
    esac
  done
fi

case "$variant" in
  mainline) REPO_URL="https://github.com/helix-editor/helix.git"; BRANCH="master" ;;
  fork)     REPO_URL="https://github.com/gj1118/helix.git";       BRANCH="master" ;;
  steel)    REPO_URL="https://github.com/mattwparas/helix.git";   BRANCH="steel-event-system" ;;
  *) echo "error: unknown variant '$variant' (use mainline, fork or steel)" >&2; exit 1 ;;
esac
SRC_DIR="${SRC_DIR:-$HOME/src/helix-$variant}"
info "Installing variant '$variant' from $REPO_URL ($BRANCH)"

# 1. Prerequisites
for cmd in git cargo; do
  command -v "$cmd" >/dev/null || { echo "error: '$cmd' not found" >&2; exit 1; }
done

# 2. Fetch source
if [[ -d "$SRC_DIR/.git" ]]; then
  info "Updating $SRC_DIR"
  git -C "$SRC_DIR" fetch origin "$BRANCH"
  git -C "$SRC_DIR" checkout "$BRANCH"
  git -C "$SRC_DIR" pull --ff-only origin "$BRANCH"
else
  info "Cloning into $SRC_DIR"
  mkdir -p "$(dirname "$SRC_DIR")"
  git clone --branch "$BRANCH" "$REPO_URL" "$SRC_DIR"
fi

# 3. Build and install
if [[ "$variant" == steel ]]; then
  # Installs hx with Steel, plus steel, steel-language-server, the dylib installer and forge.
  info "Building and installing hx with Steel (cargo xtask steel)"
  (cd "$SRC_DIR" && cargo xtask steel)
else
  info "Building and installing hx with cargo"
  cargo install --path "$SRC_DIR/helix-term" --locked --force
fi

# 4. Runtime (themes, queries, grammars)
mkdir -p "$HELIX_CONFIG_DIR"
if [[ -e "$HELIX_CONFIG_DIR/runtime" ]]; then
  backup="$HELIX_CONFIG_DIR/runtime.bak.$(date +%Y%m%d%H%M%S)"
  info "Backing up existing runtime to $backup"
  mv "$HELIX_CONFIG_DIR/runtime" "$backup"
fi
info "Copying runtime to $HELIX_CONFIG_DIR/runtime"
cp -R "$SRC_DIR/runtime" "$HELIX_CONFIG_DIR/"

# 5. Grammars (use the cargo binary explicitly, not whatever `hx` is on PATH)
info "Fetching and building tree-sitter grammars"
"$CARGO_HX" -g fetch
"$CARGO_HX" -g build

# 5b. Steel only: smith.hx plugin manager (https://github.com/kn66/smith.hx)
# Appends its setup to init.scm / helix.scm once (skipped if they already mention smith.hx).
append_scm_block() {
  local file="$1" block="$2"
  if [[ -f "$file" ]] && grep -q 'smith.hx' "$file"; then
    info "$file already sets up smith.hx, leaving it alone"
    return
  fi
  if [[ -f "$file" ]]; then
    cp "$file" "$file.bak.$(date +%Y%m%d%H%M%S)"
  fi
  info "Adding smith.hx setup to $file"
  printf '\n%s\n' "$block" >> "$file"
}

if [[ "$variant" == steel ]]; then
  FORGE="$(command -v forge || true)"
  [[ -z "$FORGE" && -x "${CARGO_HOME:-$HOME/.cargo}/bin/forge" ]] && FORGE="${CARGO_HOME:-$HOME/.cargo}/bin/forge"
  if [[ -z "$FORGE" ]]; then
    warn "forge not found, skipping smith.hx (install Steel's forge and re-run)"
  else
    info "Installing smith.hx plugin manager with forge"
    "$FORGE" pkg install --git https://github.com/kn66/smith.hx.git --force

    append_scm_block "$HELIX_CONFIG_DIR/init.scm" ';; --- smith.hx plugin manager (added by install-helix-fork.sh) ---
(require (only-in "smith.hx/smith.scm" smith-plugin smith-prune smith-init))

;; Declare plugins here, e.g.:
;; (smith-plugin "https://github.com/Ra77a3l3-jar/oil.hx.git"
;;   (config (oil-configure! #false #false)))

;; Must stay after every smith-plugin declaration.
(smith-init)'

    append_scm_block "$HELIX_CONFIG_DIR/helix.scm" ';; --- smith.hx commands (added by install-helix-fork.sh) ---
(require (only-in "smith.hx/smith.scm"
                  smith-install smith-init smith-self-update smith-ensure
                  smith-plugin smith-configure! smith-lock smith-restore
                  smith-prune smith-update smith-remove smith-enable
                  smith-disable smith-load smith-load-all smith-list))

(provide smith-install smith-init smith-self-update smith-ensure
         smith-plugin smith-configure! smith-lock smith-restore
         smith-prune smith-update smith-remove smith-enable
         smith-disable smith-load smith-load-all smith-list)'
  fi
fi

# 6. Reminder for Cmd bindings (config is left untouched)
if ! grep -q 'kitty-keyboard-protocol' "$HELIX_CONFIG_DIR/config.toml" 2>/dev/null; then
  warn "For Cmd-… bindings, add under [editor] in $HELIX_CONFIG_DIR/config.toml:"
  warn '    kitty-keyboard-protocol = "enabled"'
fi

# 7. Make sure `hx` resolves to the cargo build
if command -v brew >/dev/null && brew list --formula helix >/dev/null 2>&1; then
  warn "Homebrew helix is installed and /opt/homebrew/bin may shadow ~/.cargo/bin."
  read -r -p "Run 'brew unlink helix'? (undo with 'brew link helix') [y/N] " ans
  if [[ "$ans" =~ ^[Yy]$ ]]; then
    brew unlink helix
  fi
fi
hash -r
resolved="$(command -v hx || true)"
if [[ "$resolved" != "$CARGO_HX" ]]; then
  warn "'hx' resolves to '${resolved:-nothing}', not $CARGO_HX."
  warn "Put \$HOME/.cargo/bin earlier in PATH, or remove the other hx."
fi

# 8. Summary
info "Installed ($variant): $("$CARGO_HX" --version)"
info "hx on PATH: ${resolved:-<none>}"
if [[ "$variant" == steel ]]; then
  info "Steel config: $HELIX_CONFIG_DIR/helix.scm and init.scm"
  cat <<'EOF'
  Plugins via smith.hx (find them on https://helix-editor-plugins.com/ or https://helixplugins.xyz/):
    - declare in init.scm, before (smith-init):
        (smith-plugin "https://github.com/<author>/<plugin>.git"
          (config ...)                                 ; optional, runs after load
          (bind ("normal" ("space" "e") ":some-cmd")))  ; optional
      then restart hx or :config-reload
    - or inside hx: :smith-install owner/repo   (:smith-list, :smith-update, :smith-remove)
  Plugins are not sandboxed or vetted - check the repo before installing.
EOF
fi
cat <<'EOF'

Notes:
  - Cmd combos must not be bound by Ghostty itself; check with:
      ghostty +list-keybinds --default | grep super
    and add `keybind = cmd+<key>=unbind` to ~/.config/ghostty/config if needed.
  - If Cmd still doesn't work, try hx in Ghostty without Zellij to see which layer drops it.
  - `hx --health` should list grammars as available.
EOF
