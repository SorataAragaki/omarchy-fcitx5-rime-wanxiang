#!/usr/bin/env bash
# Fcitx5 Rime Wanxiang — dependency check and input method setup.
#
# Omarchy has no plugin install hook, so run this before enabling the widget:
#   ./setup.sh            # check, install what is missing, configure, deploy
#   ./setup.sh --check    # only report status (no changes), exit 1 if incomplete
#
# This script is intentionally explicit: it never downloads or executes remote
# code, and every package name below is a fixed literal.

set -euo pipefail

CHECK_ONLY=0
[[ ${1:-} == "--check" ]] && CHECK_ONLY=1

PACMAN_PKGS=(fcitx5 fcitx5-rime fcitx5-configtool)
AUR_PKGS=(rime-wanxiang-base-bin rime-wanxiang-updater)

PACMAN_INSTALL=()
AUR_INSTALL=()
AUR_HELPER=""
PACMAN_CMD=""

note() { printf '%s\n' "$*"; }
warn() { printf '⚠ %s\n' "$*" >&2; }

have() { command -v "$1" >/dev/null 2>&1; }

pkg_installed() { pacman -Q "$1" >/dev/null 2>&1; }

find_aur_helper() {
  for helper in yay paru; do
    if have "$helper"; then AUR_HELPER="$helper"; return 0; fi
  done
  return 1
}

find_pacman() {
  if have pacman; then PACMAN_CMD="pacman"; return 0; fi
  if have sudo && sudo -n true 2>/dev/null && have /usr/bin/pacman; then
    PACMAN_CMD="sudo pacman"
    return 0
  fi
  return 1
}

check_packages() {
  local pkg
  for pkg in "${PACMAN_PKGS[@]}"; do
    if pkg_installed "$pkg"; then
      note "  ✓ $pkg"
    else
      note "  ✗ $pkg (missing)"
      PACMAN_INSTALL+=("$pkg")
    fi
  done
  for pkg in "${AUR_PKGS[@]}"; do
    if pkg_installed "$pkg"; then
      note "  ✓ $pkg"
    else
      note "  ✗ $pkg (missing)"
      AUR_INSTALL+=("$pkg")
    fi
  done
}

install_packages() {
  if ((${#PACMAN_INSTALL[@]} > 0)); then
    note "Installing: ${PACMAN_INSTALL[*]}"
    if [[ $PACMAN_CMD == "sudo pacman" ]]; then
      sudo pacman -S --needed --noconfirm "${PACMAN_INSTALL[@]}"
    else
      pacman -S --needed --noconfirm "${PACMAN_INSTALL[@]}"
    fi
  fi
  if ((${#AUR_INSTALL[@]} > 0)); then
    if [[ -z $AUR_HELPER ]]; then
      warn "No AUR helper found (yay or paru). Install manually:"
      warn "  ${AUR_INSTALL[*]}"
      return 1
    fi
    # AUR packages are mutable third-party build recipes. Leave the helper's
    # own review prompts intact so the user can inspect each PKGBUILD and its
    # install() script before building software that handles keyboard input.
    note "Reviewing AUR packages with $AUR_HELPER (inspect PKGBUILDs when prompted): ${AUR_INSTALL[*]}"
    "$AUR_HELPER" -S --needed "${AUR_INSTALL[@]}"
  fi
}

# Write a profile with exactly one group containing keyboard-us (English US)
# and rime (中州韵), with rime as the default. A backup is always kept.
configure_profile() {
  local dir="$HOME/.config/fcitx5"
  local file="$dir/profile"

  if [[ -f $file ]] && grep -q '^Name=keyboard-us$' "$file" && grep -q '^Name=rime$' "$file"; then
    note "  ✓ Input methods already configured: keyboard-us (English US) + rime (中州韵)"
    return 0
  fi

  mkdir -p "$dir"
  if [[ -f $file ]]; then
    # Create the backup as a uniquely named, exclusively created file in the
    # same directory. The random mktemp suffix stays unique even for repeat
    # runs within the same second, so an earlier backup is never overwritten.
    # Fail closed on any error: never go on to replace a profile we could not
    # back up.
    local backup
    if ! backup="$(mktemp "$dir/profile.bak.$(date +%Y%m%d-%H%M%S).XXXXXXXX")"; then
      warn "Could not create a unique backup in $dir; aborting to protect your configuration"
      return 1
    fi
    if ! cat -- "$file" > "$backup"; then
      warn "Could not write backup $backup; aborting to protect your configuration"
      rm -f -- "$backup"
      return 1
    fi
    note "  Backed up existing profile to $backup"
  fi

  # Write to a unique temp file created exclusively in the same directory,
  # then atomically rename it into place. This keeps a crash or concurrent
  # writer from leaving a half-written profile, and mv replaces a symlink
  # itself rather than following it, so a pre-planted link cannot redirect the
  # write outside $dir.
  local tmp
  tmp="$(mktemp "$dir/.profile.XXXXXXXX")"
  cat > "$tmp" <<'EOF'
[Groups/0]
# Group Name
Name=Default
# Layout
Default Layout=us
# Default Input Method: 中州韵 (Rime)
DefaultIM=rime

[Groups/0/Items/0]
# English (US)
Name=keyboard-us

[Groups/0/Items/1]
# 中州韵 (Rime + Wanxiang)
Name=rime

[GroupOrder]
0=Default
EOF
  mv -f -- "$tmp" "$file"
  note "  ✓ Wrote $file with keyboard-us + rime"
}

deploy_rime() {
  if have fcitx5-remote && fcitx5-remote -q >/dev/null 2>&1; then
    fcitx5-remote -r || true
    note "  ✓ Rime redeploy requested"
  else
    note "  · Fcitx5 is not running; configuration will apply on next start"
  fi
}

note "Fcitx5 Rime Wanxiang — dependency check"
find_pacman || warn "pacman not available for non-root installs; packages may need sudo"
find_aur_helper || true
check_packages

if ((CHECK_ONLY)); then
  if ((${#PACMAN_INSTALL[@]} > 0 || ${#AUR_INSTALL[@]} > 0)); then
    note "Status: dependencies incomplete"
    exit 1
  fi
  note "Status: all dependencies installed"
  exit 0
fi

if ((${#PACMAN_INSTALL[@]} > 0 || ${#AUR_INSTALL[@]} > 0)); then
  note ""
  if have gum; then
    gum confirm "Install the missing packages above?" || { warn "Aborted"; exit 1; }
  else
    read -r -p "Install the missing packages above? [y/N] " answer
    [[ $answer == [yY] || $answer == [yY][eE][sS] ]] || { warn "Aborted"; exit 1; }
  fi
  install_packages
fi

note ""
note "Input method setup"
configure_profile
deploy_rime
note ""
note "Done. Restart Fcitx5 or log out and back in if the new methods do not appear yet."
