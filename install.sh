#!/bin/sh
# Install the Switch 2 FFmpeg build into the libounce portlibs prefix
# (default: $DEVKITPRO/portlibs/switch2).
#
# Usage: ./install.sh [-d|-s] [-- extra make install args]
#
#   -d, --dynamic   install the shared build (PREFIX/lib/shared)
#   -s, --static    install the static build (PREFIX/lib)
#   -h, --help      show this help
#
# With no -d/-s, every mode that has a build directory is installed (static
# first, then shared). The prefix and libdir are read from the build's
# ffbuild/config.mak, so they always match what build.sh configured.
#
# DESTDIR is honoured, e.g.:
#   DESTDIR=$PWD/stage ./install.sh -s

set -e

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BUILD_ROOT=${BUILD_ROOT:-"$ROOT/build_switch2"}

MODE=""
EXTRA_ARGS=""

usage() {
    sed -n '2,${/^#/!q;p}' "$0" | sed 's/^# \{0,1\}//'
    exit "$1"
}

while [ $# -gt 0 ]; do
    case "$1" in
        -d|--dynamic) MODE=shared ;;
        -s|--static)  MODE=static ;;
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
    exit 1
fi

if [ -f "$DEVKITPRO/switch2vars.sh" ]; then
    # shellcheck disable=SC1090
    . "$DEVKITPRO/switch2vars.sh"
else
    echo "warning: $DEVKITPRO/switch2vars.sh not found; using current environment" >&2
fi

install_mode() {
    mode=$1
    build="$BUILD_ROOT/ffmpeg-$mode"
    config="$build/ffbuild/config.mak"

    if [ ! -f "$config" ]; then
        return 1
    fi

    prefix=$(sed -n 's/^prefix=//p' "$config" | head -n 1)
    if [ -z "$prefix" ]; then
        echo "error: could not read prefix from $config" >&2
        exit 1
    fi
    # build.sh always places static libs in PREFIX/lib and shared libs in
    # PREFIX/lib/shared (the portlibs layout that switch2vars.sh links).
    if [ "$mode" = shared ]; then
        libdir="$prefix/lib/shared"
    else
        libdir="$prefix/lib"
    fi

    if [ ! -d "$build/libavcodec" ]; then
        echo "error: $build is not configured; run ./build.sh -$([ "$mode" = shared ] && echo d || echo s) first." >&2
        exit 1
    fi

    echo "==> install $mode build"
    echo "    prefix: $prefix"
    echo "    libdir: $libdir"
    [ -n "$DESTDIR" ] && echo "    DESTDIR: $DESTDIR"
    # shellcheck disable=SC2086
    make -C "$build" install DESTDIR="${DESTDIR:-}" $EXTRA_ARGS

    # FFmpeg installs doc/examples even with --disable-doc; the portlibs
    # prefix does not need them.
    share="${DESTDIR:-}$prefix/share"
    if [ -d "$share/ffmpeg" ]; then
        rm -rf "$share/ffmpeg"
        rmdir "$share" 2>/dev/null || true
    fi

    echo "==> installed $mode FFmpeg into ${DESTDIR:-}$prefix"
    if [ "$mode" = shared ]; then
        echo "    shared libraries: ${DESTDIR:-}$libdir"
        echo "    headers:          ${DESTDIR:-}$prefix/include"
    else
        echo "    static libraries: ${DESTDIR:-}$libdir"
        echo "    headers:          ${DESTDIR:-}$prefix/include"
    fi
}

if [ -n "$MODE" ]; then
    install_mode "$MODE" || {
        echo "error: no $MODE build in $BUILD_ROOT." >&2
        echo "       run ./build.sh -$([ "$MODE" = shared ] && echo d || echo s) first." >&2
        exit 1
    }
else
    installed=0
    for mode in static shared; do
        if install_mode "$mode"; then
            installed=1
        fi
    done
    if [ "$installed" = 0 ]; then
        echo "error: no FFmpeg build found in $BUILD_ROOT." >&2
        echo "       run ./build.sh -s or ./build.sh -d first." >&2
        exit 1
    fi
fi

echo
echo "done. libraries are now available to the Switch 2 portlibs:"
echo "  pkg-config --libs libavcodec libavformat libavutil ..."
