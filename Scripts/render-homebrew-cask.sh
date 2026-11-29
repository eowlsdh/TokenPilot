#!/bin/bash
set -euo pipefail

if [ "$#" -ne 2 ]; then
  echo "Usage: $0 <version-without-v> <sha256>" >&2
  exit 1
fi

VERSION="$1"
SHA256="$2"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMPLATE="${SCRIPT_DIR}/../Packaging/homebrew/Casks/tokenpilot.rb"

sed \
  -e "s/version \"[^\"]*\"/version \"${VERSION}\"/" \
  -e "s/sha256 \"[^\"]*\"/sha256 \"${SHA256}\"/" \
  "$TEMPLATE"
