#!/bin/sh
# Build FFmpeg for Nintendo Switch 2 (Horizon OS, libounce) with the T239
# viddec hardware decoders (h264_viddec, vp9_viddec, av1_viddec, vp8_viddec).
#
# Usage: ./build.sh [-d|-s] [-c] [-r] [-j N] [-p PREFIX] [-- extra configure args]
#
#   -d, --dynamic   build shared libraries, linked against libounce.so
#   -s, --static    build static libraries (default)
#   -c, --clean     delete the mode's build directory, then configure
#   -r, --reconfigure  force configure even if the flags are unchanged
#   -j N            parallel make jobs (default: nproc)
#   -p PREFIX       install prefix (default: $DEVKITPRO/portlibs/switch2)
#   -h, --help      show this help
#
# Requires devkitPro + ounce-devkit (DEVKITPRO set, ideally by sourcing
# $DEVKITPRO/switch2vars.sh). Run from msys2.
#
# Layout:
#   static  -> build_switch2/ffmpeg-static  (libs in PREFIX/lib)
#   dynamic -> build_switch2/ffmpeg-shared  (libs in PREFIX/lib/shared)
#
# Install with ./install.sh (same -d/-s selection).

set -e

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BUILD_ROOT=${BUILD_ROOT:-"$ROOT/build_switch2"}

MODE=static
CLEAN=0
RECONFIGURE=0
JOBS=""
PREFIX=""
EXTRA_ARGS=""

usage() {
    sed -n '2,${/^#/!q;p}' "$0" | sed 's/^# \{0,1\}//'
    exit "$1"
}

while [ $# -gt 0 ]; do
    case "$1" in
        -d|--dynamic) MODE=shared ;;
        -s|--static)  MODE=static ;;
        -c|--clean)   CLEAN=1 ;;
        -r|--reconfigure) RECONFIGURE=1 ;;
        -j)           shift; JOBS=$1 ;;
        -j*)          JOBS=${1#-j} ;;
        -p)           shift; PREFIX=$1 ;;
        --)           shift; EXTRA_ARGS=$*; break ;;
        -h|--help)    usage 0 ;;
        *)            echo "error: unknown option '$1'" >&2; usage 1 ;;
    esac
    shift
done

if [ -z "$DEVKITPRO" ]; then
    echo "error: DEVKITPRO is not set." >&2
    echo "  Source the Switch 2 environment first:" >&2
    echo "    . \"\$DEVKITPRO/switch2vars.sh\"" >&2
    echo "  or install ounce-devkit: https://github.com/ouncebrew/ounce-devkit" >&2
    exit 1
fi

# Dynamic builds are modules of libounce's loader: initial-exec TLS, shared
# portlibs and libounce's shared link specs. switch2vars.sh keys off this.
if [ "$MODE" = shared ]; then
    OUNCE_SHARED=1
    export OUNCE_SHARED
fi

if [ -f "$DEVKITPRO/switch2vars.sh" ]; then
    # shellcheck disable=SC1090
    . "$DEVKITPRO/switch2vars.sh"
else
    echo "warning: $DEVKITPRO/switch2vars.sh not found; using current environment" >&2
fi

PREFIX=${PREFIX:-"${PORTLIBS_PREFIX:-$DEVKITPRO/portlibs/switch2}"}
BUILD="$BUILD_ROOT/ffmpeg-$MODE"
JOBS=${JOBS:-$(nproc 2>/dev/null || echo 4)}

# switch2vars.sh exports a full toolchain flag set. The exact flags are passed
# to configure below; keep its include paths (CPPFLAGS) but drop the rest so
# -specs= is not supplied twice. Two copies of switch_shared.specs make the
# linker place .tls.align at LMA 0 and fail with "overlaps section .text".
CFLAGS= CXXFLAGS= LDFLAGS= LIBS=
export CFLAGS CXXFLAGS LDFLAGS LIBS

CPUFLAGS="-O2 -mcpu=cortex-a78c+crypto -mtp=soft -fPIC"
CPPFLAGS_EXTRA="-D__SWITCH__ -D__SWITCH2__ -D_GNU_SOURCE"
# Match the portlibs prefix and the Switch 1 portlibs used for dependencies.
PORTLIB_PATHS="-L$PREFIX/lib -L$DEVKITPRO/portlibs/switch/lib"
BOUNCE_PATHS="-L$DEVKITPRO/libounce/lib"

if [ "$MODE" = shared ]; then
    # Shared libraries are loaded by libounce's runtime linker. The specs file
    # supplies -lounce, the module start object and the soname/rpath handling.
    CFLAGS_EXTRA="$CPPFLAGS_EXTRA $CPUFLAGS -ftls-model=initial-exec"
    LDFLAGS_EXTRA="-specs=$DEVKITPRO/libounce/switch_shared.specs \
        -L$PREFIX/lib/shared -Wl,-rpath-link,$PREFIX/lib/shared \
        -L$DEVKITPRO/libounce/lib/shared $PORTLIB_PATHS $BOUNCE_PATHS"
    LIBDIR="$PREFIX/lib/shared"
    SHARED_ARGS="--enable-shared --disable-static"
else
    CFLAGS_EXTRA="$CPPFLAGS_EXTRA $CPUFLAGS -ftls-model=local-exec"
    LDFLAGS_EXTRA="-fPIE $PORTLIB_PATHS $BOUNCE_PATHS -lounce"
    LIBDIR="$PREFIX/lib"
    SHARED_ARGS="--disable-shared --enable-static"
fi

if [ ! -f "$ROOT/libavcodec/viddec.c" ]; then
    echo "error: libavcodec/viddec.c is missing; apply the Switch 2 viddec patches first." >&2
    exit 1
fi

if [ "$CLEAN" = 1 ] && [ -d "$BUILD" ]; then
    echo "==> clean $BUILD"
    rm -rf "$BUILD"
fi

mkdir -p "$BUILD"
cd "$BUILD"

# Build the configure argument list once so it can both be executed and
# fingerprinted. Word splitting of $EXTRA_ARGS is intentional (it carries
# extra configure flags after `--`).
# shellcheck disable=SC2086
set -- \
    --prefix="$PREFIX" \
    --libdir="$LIBDIR" \
    --enable-gpl --enable-version3 \
    $SHARED_ARGS \
    --cross-prefix=aarch64-none-elf- \
    --enable-cross-compile \
    --arch=aarch64 --cpu=cortex-a78c --target-os=horizon --enable-pic \
    --extra-cflags="$CFLAGS_EXTRA" \
    --extra-cxxflags="$CFLAGS_EXTRA" \
    --extra-ldflags="$LDFLAGS_EXTRA" \
    --disable-runtime-cpudetect \
    --disable-programs --disable-debug --disable-doc \
    --enable-asm --enable-neon --disable-autodetect --enable-mbedtls \
    --disable-avdevice --disable-encoders --disable-muxers \
    --enable-swscale --enable-swresample --enable-network \
    --enable-zlib --enable-bzlib --enable-libass --enable-libdav1d \
    --disable-filters --enable-filter=hflip,vflip,transpose \
    $EXTRA_ARGS

# Skip configure when the argument list and the files configure parses for
# component lists are unchanged. Tweak the source patches and it reruns.
SIG_FILE="$BUILD/.configure.sig"
SIG_NEW="$SIG_FILE.new"
{
    printf 'args:\n'
    printf '%s\n' "$@"
    printf 'configure: '
    cksum < "$ROOT/configure"
    printf 'allcodecs: '
    cksum < "$ROOT/libavcodec/allcodecs.c"
} > "$SIG_NEW"

if [ "$RECONFIGURE" = 0 ] && [ -f "$BUILD/ffbuild/config.mak" ] && \
   [ -f "$SIG_FILE" ] && cmp -s "$SIG_NEW" "$SIG_FILE"; then
    echo "==> configure unchanged, skipping (use -r to force, -c to clean)"
    rm -f "$SIG_NEW"
else
    echo "==> configure ($MODE, prefix $PREFIX)"
    "$ROOT/configure" "$@"
    mv "$SIG_NEW" "$SIG_FILE"
fi

echo "==> build (-j$JOBS)"
make -j"$JOBS"

echo
echo "done: $MODE FFmpeg built in $BUILD"
echo "      install with: ./install.sh $([ "$MODE" = shared ] && echo -d || echo -s)"
