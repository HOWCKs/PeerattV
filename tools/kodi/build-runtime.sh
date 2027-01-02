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
KODI_ABI="${KODI_ABI:-arm64-v8a}"
APP_PACKAGE="com.howcks.peerattv"
NDK_VERSION="21.4.7075529"
NDK_ROOT="$ANDROID_HOME/ndk/$NDK_VERSION"
LLVM_PREBUILT="$NDK_ROOT/toolchains/llvm/prebuilt/linux-x86_64"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PEERATTV_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

case "$KODI_ABI" in
  arm64-v8a)
    KODI_HOST="aarch64-linux-android"
    KODI_CLANG_TARGET="aarch64-linux-android"
    ;;
  armeabi-v7a)
    KODI_HOST="arm-linux-androideabi"
    # Clang's ARMv7 target is spelled armv7a, unlike Kodi's host triple.
    KODI_CLANG_TARGET="armv7a-linux-androideabi"
    ;;
  *)
    echo "Unsupported KODI_ABI: $KODI_ABI" >&2
    exit 1
    ;;
esac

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

# Apply only temporary, reviewable diagnostics hardening to the upstream
# Android templates before the official packaging step.
python3 "$SCRIPT_DIR/patch_android_runtime.py" \
  --source "$KODI_SRC/tools/android/packaging/xbmc/src"

echo "Kodi tag: $KODI_TAG"
echo "Kodi commit: $(git -C "$KODI_SRC" rev-parse HEAD)"
echo "Kodi package: $APP_PACKAGE"
echo "Kodi ABI: $KODI_ABI"
echo "Kodi host: $KODI_HOST"

cd "$KODI_SRC/tools/depends"
./bootstrap
./configure \
  --with-tarballs="$RUNNER_TEMP/kodi-tarballs" \
  --host="$KODI_HOST" \
  --with-cpu="$KODI_ABI" \
  --with-sdk-path="$ANDROID_HOME" \
  --with-ndk-path="$ANDROID_HOME/ndk/$NDK_VERSION" \
  --prefix="$KODI_PREFIX"
make -j"$KODI_JOBS"

make -C "$KODI_SRC/tools/depends/target/cmakebuildsys" \
  BUILD_DIR="$KODI_BUILD"
make -C "$KODI_BUILD" -j"$KODI_JOBS"

# CMake generates only the Java files listed in Install.cmake. Add the two
# diagnostics classes to that generated src directory before `make apk` runs
# its apk-clean/java/Gradle sequence.
python3 "$SCRIPT_DIR/stage_diagnostics.py" \
  --source "$KODI_BUILD/tools/android/packaging/xbmc/src" \
  --peerattv-root "$PEERATTV_ROOT"

# This also runs the official Android packaging step and leaves the generated
# java/, res/, assets/ and lib/ project used by integrate_android.py.
make -C "$KODI_BUILD" apk

KODI_PROJECT="$KODI_BUILD/tools/android/packaging/xbmc"
if [[ ! -f "$KODI_PROJECT/AndroidManifest.xml" ]]; then
  echo "Kodi packaging did not generate $KODI_PROJECT" >&2
  exit 1
fi
if [[ ! -f "$KODI_PROJECT/lib/$KODI_ABI/libkodi.so" ]]; then
  echo "Kodi packaging did not generate $KODI_PROJECT/lib/$KODI_ABI/libkodi.so" >&2
  find "$KODI_PROJECT/lib" -name libkodi.so -print >&2 || true
  exit 1
fi

# Build the small diagnostics library with the same NDK/ABI as Kodi. It is
# deliberately independent of libkodi.so so Java can load it first and catch
# a missing/incompatible Kodi library without losing the diagnostics channel.
# Use the generic Clang driver with an explicit Android target. NDK 21.4
# provides this driver for every ABI and avoids host/triple wrapper differences.
NATIVE_COMPILER="$LLVM_PREBUILT/bin/clang++"
if [[ ! -x "$NATIVE_COMPILER" ]]; then
  NATIVE_COMPILER="$(find "$NDK_ROOT/toolchains/llvm/prebuilt" -type f \
    -name clang++ -print -quit)"
fi
if [[ -z "$NATIVE_COMPILER" || ! -x "$NATIVE_COMPILER" ]]; then
  echo "NDK clang++ not found for $KODI_ABI" >&2
  exit 1
fi
NATIVE_TARGET=(--target "${KODI_CLANG_TARGET}23")
NATIVE_OUTPUT="$KODI_PROJECT/lib/$KODI_ABI/libpeerattv_diagnostics.so"
"$NATIVE_COMPILER" \
  "${NATIVE_TARGET[@]}" \
  -shared -fPIC -O2 -std=c++17 -Wall -Wextra \
  "$SCRIPT_DIR/native/peerattv_diagnostics.cpp" \
  -o "$NATIVE_OUTPUT.tmp" \
  -landroid -llog -ldl
mv "$NATIVE_OUTPUT.tmp" "$NATIVE_OUTPUT"
if [[ ! -s "$NATIVE_OUTPUT" ]]; then
  echo "Native diagnostics library was not produced: $NATIVE_OUTPUT" >&2
  exit 1
fi

verify_native_abi() {
  local library="$1"
  local expected_class expected_machine header
  case "$KODI_ABI" in
    arm64-v8a)
      expected_class="ELF64"
      expected_machine="AArch64"
      ;;
    armeabi-v7a)
      expected_class="ELF32"
      expected_machine="ARM"
      ;;
  esac
  if ! command -v readelf >/dev/null 2>&1; then
    echo "readelf is required to validate $library" >&2
    return 1
  fi
  header="$(readelf -h "$library")"
  if ! grep -q "Class:[[:space:]]*$expected_class" <<<"$header" ||
     ! grep -q "Machine:[[:space:]]*$expected_machine" <<<"$header"; then
    echo "Unexpected ELF ABI in $library (expected $expected_class/$expected_machine)" >&2
    return 1
  fi
}
verify_native_abi "$KODI_PROJECT/lib/$KODI_ABI/libkodi.so"
verify_native_abi "$NATIVE_OUTPUT"

# Keep the upstream license notices with the redistributed runtime.  These
# files are copied into assets and therefore into the final APK.
mkdir -p "$KODI_PROJECT/assets/kodi"
cp "$KODI_SRC/LICENSE.md" "$KODI_PROJECT/assets/kodi/LICENSE.md"
cp -R "$KODI_SRC/LICENSES" "$KODI_PROJECT/assets/kodi/"
cat > "$KODI_PROJECT/assets/kodi/SOURCE.txt" <<EOF
Kodi $KODI_TAG
Commit: $(git -C "$KODI_SRC" rev-parse HEAD)
Package: $APP_PACKAGE
ABI: $KODI_ABI
The runtime was built from the official xbmc/xbmc source. No third-party
add-on repository or stream is installed by this build.
PeerattV adds libpeerattv_diagnostics.so for persistent native crash capture.
EOF

cat > "$RUNNER_TEMP/kodi-build-info.txt" <<EOF
tag=$KODI_TAG
commit=$(git -C "$KODI_SRC" rev-parse HEAD)
package=$APP_PACKAGE
abi=$KODI_ABI
ndk=$NDK_VERSION
native_diagnostics=$NATIVE_OUTPUT
project=$KODI_PROJECT
EOF
cat "$RUNNER_TEMP/kodi-build-info.txt"
