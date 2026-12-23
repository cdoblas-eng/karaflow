#!/bin/sh
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0
# Required Notice: Copyright (c) 2026 cdoblas-eng
# https://polyformproject.org/licenses/noncommercial/1.0.0

set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
root=$(CDPATH= cd -- "$here/../.." && pwd)
version=$(cat "$here/VERSION")
revision=e62ba9f02c9cc03883cbc741a1ff4620f4666f31
upstream=${1:?Indica el clon de referencia de USDX}
name="Karaflow-$version-macOS-arm64"
out="$root/dist"
package="$out/$name"
mkdir -p "$out"
if [ -e "$package" ] || [ -e "$package.zip" ] || [ -e "$package.zip.sha256" ]; then
  printf '%s\n' "Ya existe un paquete con ese nombre. Conserva el anterior antes de reconstruir." >&2
  exit 1
fi

if [ "$#" -gt 1 ]; then
  app=$2
else
  executable=$(sh "$root/experiments/local-control/build.sh" "$upstream" control)
  app=${executable%/Contents/MacOS/ultrastardx}
fi
test -x "$app/Contents/MacOS/ultrastardx"
codesign --verify --deep --strict "$app"
test "$(lipo -archs "$app/Contents/MacOS/ultrastardx")" = arm64
test "$(plutil -extract NSHighResolutionCapable raw "$app/Contents/Info.plist")" = true
cmp "$root/experiments/local-control/art/brand/karaflow.icns" "$app/Contents/Resources/ultrastardx.icns"
cmp "$root/experiments/local-control/art/brand/ultrastardx-icon.png" "$app/Contents/Resources/icons/ultrastardx-icon.png"
cmp "$root/experiments/local-control/art/brand/karaflow-home-bg.jpg" "$app/Contents/Resources/icons/karaflow-home-bg.jpg"
cmp "$root/experiments/local-control/art/brand/karaflow-home-mark.png" "$app/Contents/Resources/icons/karaflow-home-mark.png"
for texture in "$root"/experiments/local-control/art/Modern/*.png "$root"/experiments/local-control/art/Modern/*.jpg; do
  cmp "$texture" "$app/Contents/themes/Modern/${texture##*/}"
done

for avatar in "$root"/experiments/local-control/art/avatars/*.png; do
  cmp "$avatar" "$app/Contents/avatars/karaflow/${avatar##*/}"
done

for font in "$root"/experiments/local-control/art/fonts/PlusJakartaSans/*.ttf; do
  cmp "$font" "$app/Contents/fonts/PlusJakartaSans/${font##*/}"
done

stage=$(mktemp -d "$out/.karaflow-package.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
destination="$stage/$name"
launcher="$destination/KaraFlow.app"
resources="$launcher/Contents/Resources"
helpers="$launcher/Contents/Helpers"
mkdir -p "$helpers" "$launcher/Contents/MacOS" "$resources/local-control"
xcrun clang -arch arm64 -framework Foundation "$here/launcher.m" -o "$launcher/Contents/MacOS/karaflow"
cp "$here/launcher.plist" "$launcher/Contents/Info.plist"
plutil -insert CFBundleShortVersionString -string "${version%%-*}" "$launcher/Contents/Info.plist"
cp "$root/experiments/local-control/art/brand/karaflow.icns" "$launcher/Contents/Resources/"
target=${CARGO_TARGET_DIR:-"$stage/target"}
cargo build --locked --release --manifest-path "$root/experiments/local-web/rust/Cargo.toml" --target-dir "$target"
install -m 755 "$target/release/karaflow-web" "$helpers/karaflow-web"
test "$(lipo -archs "$helpers/karaflow-web")" = arm64
ditto "$app" "$helpers/KaraFlow.app"
cp "$here/karaflow.py" "$here/VERSION" "$resources/"
cp "$here/LEEME.md" "$here/VERSION" "$destination/"
cp "$root/LICENCIAS.md" "$destination/"
cp "$root/experiments/local-control/art/avatars/README.md" "$destination/AVATARES.md"
cp -R "$root/licenses" "$destination/"
cp "$root/experiments/local-control/control.py" "$resources/local-control/"
cp "$root/experiments/local-web/song_sources.py" "$resources/"
git -C "$upstream" show "$revision:LICENSE" > "$destination/LICENSE-USDX.txt"
git -C "$upstream" show "$revision:COPYRIGHT.txt" > "$destination/COPYRIGHT-USDX.txt"

mkdir -p "$stage/fuentes/USDX" "$stage/fuentes/Karaflow/experiments"
git -C "$upstream" archive -o "$stage/usdx.tar" --format=tar "$revision"
tar -xf "$stage/usdx.tar" -C "$stage/fuentes/USDX"
(
  cd "$stage/fuentes/USDX"
  GIT_CEILING_DIRECTORIES=$(cd .. && pwd -P)
  export GIT_CEILING_DIRECTORIES
  git apply "$root/experiments/local-control/usdx.patch"
  git apply "$root/experiments/local-control/brand.patch"
  git apply "$root/experiments/local-control/lobby.patch"
  git apply "$root/experiments/local-control/stage.patch"
  git apply "$root/experiments/local-control/selector.patch"
  git apply "$root/experiments/local-control/selector-menu.patch"
  git apply "$root/experiments/local-control/players.patch"
  git apply "$root/experiments/local-control/panels.patch"
  git apply "$root/experiments/local-control/options-sub.patch"
  git apply "$root/experiments/local-control/hidpi.patch"
  cp "$root"/experiments/local-control/ULocal*.pas src/base/
  mkdir -p game/avatars/karaflow
  cp "$root"/experiments/local-control/art/avatars/*.png game/avatars/karaflow/
  cp "$root"/experiments/local-control/art/Modern/*.png "$root"/experiments/local-control/art/Modern/*.jpg game/themes/Modern/
  python3 "$root/experiments/local-control/brand-assets.py" game
)
cp -R "$root/experiments/local-control" "$stage/fuentes/Karaflow/experiments/"
web_source="$stage/fuentes/Karaflow/experiments/local-web"
mkdir -p "$web_source/rust"
cp "$root"/experiments/local-web/*.* "$web_source/"
cp -R "$root"/experiments/local-web/rust/Cargo.toml "$root"/experiments/local-web/rust/Cargo.lock \
  "$root"/experiments/local-web/rust/src "$web_source/rust/"
cp -R "$root/release" "$stage/fuentes/Karaflow/"
cp "$root/LICENCIAS.md" "$stage/fuentes/Karaflow/"
cp -R "$root/licenses" "$stage/fuentes/Karaflow/"
tar --exclude='__pycache__' -czf "$destination/Fuentes.tar.gz" -C "$stage/fuentes" USDX Karaflow
printf 'Karaflow %s\nUSDX %s\nArquitectura ARM64\n' "$version" "$revision" > "$destination/BUILD.txt"

codesign --force --sign - "$helpers/karaflow-web"
codesign --force --sign - "$launcher"
codesign --verify --deep --strict "$launcher"
codesign --verify --deep --strict "$helpers/KaraFlow.app"
ditto -c -k --sequesterRsrc --keepParent "$destination" "$stage/$name.zip"
(cd "$stage" && shasum -a 256 "$name.zip" > "$name.zip.sha256")
mv "$destination" "$package"
mv "$stage/$name.zip" "$stage/$name.zip.sha256" "$out/"
printf '%s\n' "$package.zip"
