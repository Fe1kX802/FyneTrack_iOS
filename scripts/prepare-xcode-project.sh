#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ARCHIVE="$ROOT/FyneTrack.xcodeproj.zip"
PROJECT_DIR="$ROOT/FyneTrack.xcodeproj"

if [[ ! -f "$ARCHIVE" ]]; then
  echo "Missing project archive: $ARCHIVE" >&2
  exit 1
fi

if ! command -v ruby >/dev/null 2>&1 || ! command -v gem >/dev/null 2>&1; then
  echo "Ruby and RubyGems are required. Install Ruby first (for example: brew install ruby)." >&2
  exit 1
fi

if ! ruby -e 'require "rubygems"; exit(Gem::Version.new(RUBY_VERSION) >= Gem::Version.new("2.6") ? 0 : 1)'; then
  echo "Ruby 2.6 or newer is required. Install a newer Ruby (for example: brew install ruby)." >&2
  exit 1
fi

if ! ruby -e 'require "xcodeproj"' >/dev/null 2>&1; then
  gem install --user-install xcodeproj -v 1.28.1 --no-document
fi

rm -rf "$PROJECT_DIR"
unzip -q "$ARCHIVE" -d "$ROOT"

if [[ ! -d "$PROJECT_DIR" ]]; then
  PROJECT_DIR="$(find "$ROOT" -maxdepth 3 -type d -name '*.xcodeproj' -print -quit)"
fi

if [[ -z "${PROJECT_DIR:-}" || ! -d "$PROJECT_DIR" ]]; then
  echo "Could not locate the extracted .xcodeproj bundle." >&2
  exit 1
fi

ruby "$ROOT/scripts/add-distortion-waves-package.rb" "$PROJECT_DIR"

echo
echo "Xcode project is ready: $PROJECT_DIR"
echo "Open it in Xcode and wait for Swift Package Manager to resolve dependencies."

if [[ "${1:-}" != "--no-open" ]]; then
  open "$PROJECT_DIR"
fi
