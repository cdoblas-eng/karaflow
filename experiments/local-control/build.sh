#!/bin/sh
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

set -eu
sha=e62ba9f02c9cc03883cbc741a1ff4620f4666f31
here=$(cd "$(dirname "$0")" && pwd)
dest=$(mktemp -d /private/tmp/karaflow-h1.XXXXXX)
echo "$dest" >&2
git clone -q --no-hardlinks "$1" "$dest"
cd "$dest"
git checkout -q --detach "$sha"
case "${2:-control}" in
  control) git apply "$here/usdx.patch"
           git apply "$here/brand.patch"
           git apply "$here/lobby.patch"
           git apply "$here/stage.patch"
           git apply "$here/selector.patch"
           git apply "$here/selector-menu.patch"
           git apply "$here/players.patch"
           git apply "$here/panels.patch"
           git apply "$here/options-sub.patch"
           git apply "$here/hidpi.patch"
           mkdir -p game/avatars/karaflow
           cp "$here"/art/avatars/*.png game/avatars/karaflow/
           cp "$here"/art/Modern/*.png "$here"/art/Modern/*.jpg game/themes/Modern/
           cp "$here"/ULocal*.pas src/base/
           python3 "$here/brand-assets.py" game ;;
  baseline) ;;
  *) exit 2 ;;
esac
if [ "${3:-}" = measure ]; then
  git apply "$here/measure.patch"
elif [ "${3:-}" = race ] && [ "${2:-control}" = control ]; then
  git apply "$here/race.patch"
fi
./autogen.sh > build.log 2>&1
PKG_CONFIG_PATH=/opt/homebrew/opt/sqlite/lib/pkgconfig ./configure --without-opencv --without-portaudio >> build.log 2>&1
make macos-standalone-app >> build.log 2>&1
if [ "${2:-control}" = control ]; then
  cp "$here/art/brand/karaflow.icns" "UltraStar Deluxe.app/Contents/Resources/ultrastardx.icns"
  plutil -replace CFBundleDisplayName -string "KaraFlow" "UltraStar Deluxe.app/Contents/Info.plist"
  plutil -replace CFBundleName -string "KaraFlow" "UltraStar Deluxe.app/Contents/Info.plist"
  plutil -replace CFBundleGetInfoString -string "KaraFlow" "UltraStar Deluxe.app/Contents/Info.plist"
  mv "UltraStar Deluxe.app" "KaraFlow.app"
  codesign --force --deep --sign - "KaraFlow.app" >> build.log 2>&1
  codesign --verify --deep --strict "KaraFlow.app"
  echo "$dest/KaraFlow.app/Contents/MacOS/ultrastardx"
else
  codesign --verify --deep --strict "UltraStar Deluxe.app"
  echo "$dest/UltraStar Deluxe.app/Contents/MacOS/ultrastardx"
fi
