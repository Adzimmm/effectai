#!/bin/zsh
# Build EffectAI.app (EffectCraft, the AdzimKraf fork, with the Agent panel) and install it, so it shows in Spotlight and
# Launchpad.
#   adzim/make_app.sh [--skip-build] [--dest /Applications]
# Needs adzim-agent beside this repo (the shared Agent panel and brain). Signed ad hoc: for this Mac only. Low
# parallelism, for an 8 GB Mac.
set -e
ROOT=${0:A:h:h}
SKIP=0; DEST=/Applications
while (( $# )); do
  case $1 in --skip-build) SKIP=1;; --dest) DEST=$2; shift;; *) echo "unknown argument: $1"; exit 2;; esac; shift
done
cd "$ROOT"
[[ -f ../adzim-agent/brain/kraf_otak.py ]] || { echo "adzim-agent is missing beside this repo (git clone it to ../adzim-agent)"; exit 1; }
(( SKIP )) || CARGO_BUILD_JOBS=2 cargo build --release -p effectcraft -p effectcraft-cli
VERSION=$(sed -n 's/^version *= *"\(.*\)"/\1/p' Cargo.toml | head -1)
SHA=$(git rev-parse HEAD)
NAME=EffectAI; BUNDLE_ID=my.adzim.effectkraf
WORK=$ROOT/target/effectai-app; APP="$WORK/$NAME.app"
rm -rf "$WORK"; mkdir -p "$APP"/Contents/{MacOS,Resources/adzim}

# the launcher (sets up the Agent panel's folders) is the bundle's executable; it execs the engine
cp target/release/effectcraft "$APP/Contents/MacOS/effectai-engine"
cp adzim/app-launcher.zsh "$APP/Contents/MacOS/$NAME"
chmod 755 "$APP/Contents/MacOS/$NAME"
cp target/release/effectcraft-cli "$APP/Contents/MacOS/effectcraft-cli"
cp ../adzim-agent/brain/{kraf_otak.py,agent_jobs.py,agent_login.py,agent_pictures.py} adzim/EFFECTAI.md "$APP/Contents/Resources/adzim/"   # the brain is shared (adzim-agent)
# the icon, from the 1024 px logo (macOS's own sips and iconutil)
ICONSET="$WORK/$NAME.iconset"; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s adzim/brand/EffectAI-1024.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s * 2)) $((s * 2)) adzim/brand/EffectAI-1024.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/$NAME.icns"; rm -rf "$ICONSET"
for f in README.md LICENSE-MIT LICENSE-APACHE NOTICE ATTRIBUTION.md; do [[ -f $f ]] && cp $f "$APP/Contents/Resources/"; done
BUILD_JSON="{\"version\": \"$VERSION\", \"commit\": \"$SHA\", \"branch\": \"$(git rev-parse --abbrev-ref HEAD)\", \"repo\": \"$ROOT\", \"built\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\""
print -r -- "$BUILD_JSON}" > "$APP/Contents/Resources/adzim-build.json"
print -r -- "$BUILD_JSON, \"app_name\": \"$NAME\", \"engine\": \"effectai-engine\"}" > "$APP/Contents/Resources/adzim/build.json"
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$APP/Contents/Resources/adzim/build.json"

# EffectCraft's Info.plist, as EffectAI
sed -e "s/@VERSION@/$VERSION/g" -e "s/@SHORT_VERSION@/${VERSION%%-*}/g" -e "s/@BUILD_SHA@/$SHA/g" \
    -e "s|<string>ai.storyteller.effectcraft</string>|<string>$BUNDLE_ID</string>|" \
    -e "s|<string>EffectCraft</string>|<string>$NAME</string>|g" \
    -e 's|Copyright © the EffectCraft authors.|EffectAI (AdzimKraf), built on EffectCraft © the EffectCraft authors.|' \
    -e 's|UTExportedTypeDeclarations|UTImportedTypeDeclarations|' \
    packaging/macos/Info.plist.in > "$APP/Contents/Info.plist"
plutil -replace CFBundleIconFile -string "$NAME.icns" "$APP/Contents/Info.plist" 2>/dev/null || true
plutil -lint "$APP/Contents/Info.plist" >/dev/null
printf 'APPL????' > "$APP/Contents/PkgInfo"
xattr -cr "$APP"
codesign --force --sign - "$APP/Contents/MacOS/effectcraft-cli"
codesign --force --sign - --entitlements packaging/macos/entitlements.plist "$APP/Contents/MacOS/effectai-engine"
codesign --force --sign - --entitlements packaging/macos/entitlements.plist "$APP"
codesign --verify --strict "$APP"

[[ -d "$DEST/$NAME.app" ]] && rm -rf "$DEST/$NAME.app"
ditto "$APP" "$DEST/$NAME.app"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST/$NAME.app"
echo "Installed $DEST/$NAME.app ($VERSION, ${SHA:0:7})"
