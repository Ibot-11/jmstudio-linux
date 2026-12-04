#!/usr/bin/env bash
# Build the patched Wine DLLs that make the scanner visible to JMStudio.
#
#   devenum.dll  0001: DirectShow reports a Windows-style USB DevicePath for each camera
#                      (Wine says "dummy_videoN", so JMStudio cannot read the vendor/product ID)
#                0003: the camera's display name is "@device:pnp:<DevicePath>" like on Windows
#                      (JMStudio's Moose module parses vid_/&mi_ out of it)
#                0007: a USB camera's FriendlyName is its interface string like on Windows
#                      ("JMM8xxxxxx_A" instead of "KYT Camera A: JMM8xxxxxx_A"; JMStudio takes
#                      the scanner's serial number from it)
#   mf.dll       0002: Media Foundation lists the cameras (Qt's camera list, which JMStudio
#                      uses to find the scanner's serial number, is empty without it)
#   qcapjm       0004: the camera filter gets IAMCameraControl and more V4L2 controls (exposure,
#                      gain, ...). JMStudio sets the scanner's LED brightness through the
#                      camera's exposure. Built as a renamed copy (qcapjm.dll + qcapjm.so),
#                      because the Linux half cannot replace Proton's own qcap.so.
#                0006: the camera filter waits for the next frame in poll() with a short timeout
#                      instead of spinning, so stopping the graph cannot wait forever for a
#                      camera that stopped sending frames (it held JMStudio's global OpenCV lock)
#
# All are built from the Wine 11.0 release sources with clang; nothing is installed.
# Output: devenum.dll, mf.dll and overlay/{x86_64-windows/qcapjm.dll,x86_64-unix/qcapjm.so}.
# Needs: clang, lld, llvm-dlltool, flex, bison, gcc, make, patch, curl, tar, xz, the kernel headers
# (linux/videodev2.h) and the libv4l2 headers (libv4l2.h).
# Without libv4l2, qcapjm cannot convert the scanner's MJPEG frames: JMStudio still "connects",
# but no frame ever arrives and the scanner's LEDs stay off.
# Usage: build.sh [OUTPUT_DIR]      (default: ./camerafix-build-out)
set -euo pipefail

WINE_VERSION="11.0"
WINE_URL="https://dl.winehq.org/wine/source/$WINE_VERSION/wine-$WINE_VERSION.tar.xz"
# Release archive; its detached signature (…tar.xz.sign) verifies against Alexandre Julliard's key
# DA23 579A 74D4 AD9A F9D3  F945 CEFA C8EA AF17 519D.
WINE_SHA256="c07a6857933c1fc60dff5448d79f39c92481c1e9db5aa628db9d0358446e0701"
DLLS=(devenum mf)

HERE="$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
OUT="$(realpath -m "${1:-./camerafix-build-out}")"
WORK="${XDG_CACHE_HOME:-$HOME/.cache}/jmstudio-linux/wine-build"

die() { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
msg() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }

for c in clang lld-link llvm-dlltool flex bison gcc make patch curl tar xz sha256sum; do
	command -v "$c" >/dev/null || die "missing build tool: $c"
done
[[ -f /usr/include/linux/videodev2.h ]] || die "missing the kernel headers (linux/videodev2.h): install linux-api-headers (Arch) or linux-libc-dev (Debian/Ubuntu)"
[[ -f /usr/include/libv4l2.h ]] || die "missing the libv4l2 headers (libv4l2.h): install v4l-utils (Arch), libv4l-dev (Debian/Ubuntu) or libv4l-devel (Fedora/openSUSE)"

mkdir -p "$WORK" "$OUT"
TARBALL="$WORK/wine-$WINE_VERSION.tar.xz"
if [[ ! -f $TARBALL ]]; then
	msg "downloading $WINE_URL (33 MB)"
	curl -fsSL -o "$TARBALL.part" "$WINE_URL"
	mv "$TARBALL.part" "$TARBALL"
fi
echo "$WINE_SHA256  $TARBALL" | sha256sum -c --quiet - || die "checksum mismatch for $TARBALL (delete it and retry)"

SRC="$WORK/wine-$WINE_VERSION"
rm -rf "$SRC" "$WORK/build"
msg "unpacking and patching"
tar -C "$WORK" -xf "$TARBALL"
for p in "$HERE"/0*.patch; do patch -d "$SRC" -p1 --quiet < "$p"; done

msg "configuring (PE target via clang, only what the DLLs need)"
mkdir -p "$WORK/build"
cd "$WORK/build"
"$SRC/configure" --enable-archs=x86_64 --with-mingw=clang --disable-tests --without-x --without-wayland \
	--without-alsa --without-pulse --without-oss --without-cups --without-sane --without-gphoto \
	--without-pcap --without-krb5 --without-gstreamer --without-ffmpeg --without-vulkan \
	--without-opencl --without-usb --without-udev --without-sdl --without-freetype > configure.log 2>&1 \
	|| die "configure failed, see $WORK/build/configure.log"
# configure silently leaves libv4l2 out when it cannot link it; the camera filter is useless then.
grep -q '^checking for -lv4l2\.\.\. libv4l2' configure.log \
	|| die "configure did not find libv4l2 (see $WORK/build/configure.log); install the libv4l2 development package"

msg "building ${DLLS[*]} qcapjm"
targets=(dlls/qcap/x86_64-windows/qcapjm.dll dlls/qcap/qcapjm.so)
for d in "${DLLS[@]}"; do targets+=("dlls/$d/x86_64-windows/$d.dll"); done
make -j"$(nproc)" "${targets[@]}" > make.log 2>&1 || die "build failed, see $WORK/build/make.log"

for d in "${DLLS[@]}"; do cp "dlls/$d/x86_64-windows/$d.dll" "$OUT/$d.dll"; done
rm -rf "$OUT/overlay"
mkdir -p "$OUT/overlay/x86_64-windows" "$OUT/overlay/x86_64-unix"
cp dlls/qcap/x86_64-windows/qcapjm.dll "$OUT/overlay/x86_64-windows/"
cp dlls/qcap/qcapjm.so "$OUT/overlay/x86_64-unix/"
# Which patches this build was made from; jmstudio-linux uses it to notice an out-of-date build.
cat "$HERE"/0*.patch "$HERE/build.sh" | sha256sum | cut -d' ' -f1 > "$OUT/.built-patches"
msg "built ${DLLS[*]} and the qcapjm overlay in $OUT"
