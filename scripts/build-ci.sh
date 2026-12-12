#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
umask 022
chmod a+rX control KidsHome/control
make ipa

# Use a temporary directory for the tweak to keep its package staging isolated.
tweak_dir="$(mktemp -d)"
trap 'rm -rf "$tweak_dir"' EXIT
cp KidsHome/Makefile KidsHome/control KidsHome/KidsHome.plist KidsHome/KidsHome.xm "$tweak_dir/"
# Prefer Ubuntu's plistutil, which is linked to the libplist installed in the
# build host; the toolchain's bundled copy expects a newer shared library.
PATH="/usr/bin:$PATH" make -C "$tweak_dir" package FINALPACKAGE=1
cp "$tweak_dir"/packages/*.deb dist/KidsHome.deb
