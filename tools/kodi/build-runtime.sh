#!/usr/bin/env bash
# Build the official Kodi Android runtime for the isolated PeerattV host.
# Run in the dedicated GitHub Actions job after installing the Android SDK/NDK
# and the native build dependencies documented by Kodi 21.3.
set -euo pipefail

: "${RUNNER_TEMP:?RUNNER_TEMP must be set}"
: "${ANDROID_HOME:?ANDROID_HOME must be set}"

KODI_TAG="${KODI_TAG:-21.3-Omega}"
KODI_SRC="${KODI_SRC:-$RUNNER_TEMP/kodi-src}"
KODI_BUILD="${KODI_BUILD:-$RUNNER_TEMP/kodi-build}"
KODI_PREFIX="${KODI_PREFIX:-$RUNNER_TEMP/kodi-depends}"
KODI_JOBS="${KODI_JOBS:-2}"
APP_PACKAGE="com.howcks.peerattv"
NDK_VERSION="21.4.7075529"

if [[ -e "$KODI_SRC" || -e "$KODI_BUILD" ]]; then
  echo "Kodi source/build path already exists; use a clean CI workspace" >&2
  exit 1
fi

git clone --depth 1 --branch "$KODI_TAG" \
  https://github.com/xbmc/xbmc.git "$KODI_SRC"

# The upstream default is org.xbmc.kodi.  Changing only this value in the
# temporary checkout keeps Java, JNI, resources and applicationId consistent
# when Kodi is embedded in PeerattV.  No upstream source is committed here.
sed -i -E "s/^APP_PACKAGE[[:space:]].*/APP_PACKAGE $APP_PACKAGE/" \
  "$KODI_SRC/version.txt"
grep -qx "APP_PACKAGE $APP_PACKAGE" "$KODI_SRC/version.txt"

echo "Kodi tag: $KODI_TAG"
echo "Kodi commit: $(git -C "$KODI_SRC" rev-parse HEAD)"
echo "Kodi package: $APP_PACKAGE"
echo "Kodi ABI: arm64-v8a"

cd "$KODI_SRC/tools/depends"
./bootstrap
./configure \
  --with-tarballs="$RUNNER_TEMP/kodi-tarballs" \
  --host=aarch64-linux-android \
  --with-sdk-path="$ANDROID_HOME" \
  --with-ndk-path="$ANDROID_HOME/ndk/$NDK_VERSION" \
  --prefix="$KODI_PREFIX"
make -j"$KODI_JOBS"

make -C "$KODI_SRC/tools/depends/target/cmakebuildsys" \
  BUILD_DIR="$KODI_BUILD"
make -C "$KODI_BUILD" -j"$KODI_JOBS"
# This also runs the official Android packaging step and leaves the generated
# java/, res/, assets/ and lib/ project used by integrate_android.py.
make -C "$KODI_BUILD" apk

KODI_PROJECT="$KODI_BUILD/tools/android/packaging/xbmc"
if [[ ! -f "$KODI_PROJECT/AndroidManifest.xml" ]]; then
  echo "Kodi packaging did not generate $KODI_PROJECT" >&2
  exit 1
fi

# Keep the upstream license notices with the redistributed runtime.  These
# files are copied into assets and therefore into the final APK.
mkdir -p "$KODI_PROJECT/assets/kodi"
cp "$KODI_SRC/LICENSE.md" "$KODI_PROJECT/assets/kodi/LICENSE.md"
cp -R "$KODI_SRC/LICENSES" "$KODI_PROJECT/assets/kodi/"
cat > "$KODI_PROJECT/assets/kodi/SOURCE.txt" <<EOF
Kodi $KODI_TAG
Commit: $(git -C "$KODI_SRC" rev-parse HEAD)
Package: $APP_PACKAGE
ABI: arm64-v8a
The runtime was built from the official xbmc/xbmc source. No third-party
add-on repository or stream is installed by this build.
EOF

cat > "$RUNNER_TEMP/kodi-build-info.txt" <<EOF
tag=$KODI_TAG
commit=$(git -C "$KODI_SRC" rev-parse HEAD)
package=$APP_PACKAGE
abi=arm64-v8a
ndk=$NDK_VERSION
project=$KODI_PROJECT
EOF
cat "$RUNNER_TEMP/kodi-build-info.txt"
