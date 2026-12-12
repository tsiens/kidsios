#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
umask 022
chmod a+rX control KidsHome/control
make ipa

# Build the tweak in the container's local filesystem so shared folders with
# restrictive permissions do not prevent dpkg from creating its control dir.
tweak_dir="$(mktemp -d)"
trap 'rm -rf "$tweak_dir"' EXIT
cp KidsHome/Makefile KidsHome/control KidsHome/KidsHome.plist KidsHome/KidsHome.xm "$tweak_dir/"
# Prefer Ubuntu's plistutil, which is linked to the libplist installed in the
# builder image; the toolchain's bundled copy expects a newer shared library.
PATH="/usr/bin:$PATH" make -C "$tweak_dir" package FINALPACKAGE=1
cp "$tweak_dir"/packages/*.deb dist/KidsHome.deb
