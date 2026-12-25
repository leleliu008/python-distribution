#!/bin/sh

set -e

COLOR_GREEN='\033[0;32m'
COLOR_PURPLE='\033[0;35m'
COLOR_OFF='\033[0m'

run() {
    printf '%b\n' "${COLOR_PURPLE}==>${COLOR_OFF} ${COLOR_GREEN}$*${COLOR_OFF}"
    "$@"
}

__setup_midnightbsd() {
    run $sudo mport index
    run $sudo mport update perl5 || true
    run $sudo mport install coreutils findutils gsed gmake || true

    run $sudo ln -sf /usr/local/bin/gln        bin/ln
    run $sudo ln -sf /usr/local/bin/gsed       bin/sed
    run $sudo ln -sf /usr/local/bin/gmake      bin/make
    run $sudo ln -sf /usr/local/bin/gfind      bin/find
    run $sudo ln -sf /usr/local/bin/gstat      bin/stat
    run $sudo ln -sf /usr/local/bin/gdate      bin/date
    run $sudo ln -sf /usr/local/bin/ghead      bin/head
    run $sudo ln -sf /usr/local/bin/gnproc     bin/nproc
    run $sudo ln -sf /usr/local/bin/gbase64    bin/base64
    run $sudo ln -sf /usr/local/bin/gunlink    bin/unlink
    run $sudo ln -sf /usr/local/bin/ginstall   bin/install
    run $sudo ln -sf /usr/local/bin/grealpath  bin/realpath
    run $sudo ln -sf /usr/local/bin/gsha256sum bin/sha256sum
}

__setup_dragonflybsd() {
    run $sudo pkg install -y coreutils findutils gsed gmake

    run $sudo ln -sf /usr/local/bin/gln        bin/ln
    run $sudo ln -sf /usr/local/bin/gsed       bin/sed
    run $sudo ln -sf /usr/local/bin/gmake      bin/make
    run $sudo ln -sf /usr/local/bin/gfind      bin/find
    run $sudo ln -sf /usr/local/bin/gstat      bin/stat
    run $sudo ln -sf /usr/local/bin/gdate      bin/date
    run $sudo ln -sf /usr/local/bin/ghead      bin/head
    run $sudo ln -sf /usr/local/bin/gnproc     bin/nproc
    run $sudo ln -sf /usr/local/bin/gbase64    bin/base64
    run $sudo ln -sf /usr/local/bin/gunlink    bin/unlink
    run $sudo ln -sf /usr/local/bin/ginstall   bin/install
    run $sudo ln -sf /usr/local/bin/grealpath  bin/realpath
    run $sudo ln -sf /usr/local/bin/gsha256sum bin/sha256sum
}

__setup_freebsd() {
    FREEBSD_VERSION="$(freebsd-version)"
    FREEBSD_VERSION="${FREEBSD_VERSION%-*}"

    case $FREEBSD_VERSION in
        15.0)
            for x in 'grep-3.12' 'gsed-4.10' 'gmake-4.4.1' 'coreutils-9.12' 'findutils-4.11.0'
            do
                f="$x-freebsd-14.5-amd64.release.tar.xz"
                run curl -LO "https://github.com/leleliu008/uppm-package-repository-freebsd-14.5-amd64/releases/download/2026.12.07/$f"
                run bsdtar xf "$f" --strip-components=1
            done
            ;;
        13.*)
            for x in 'grep-3.12' 'gsed-4.9' 'gmake-4.4.1' 'coreutils-9.4' 'findutils-4.9.0'
            do
                f="$x-freebsd-13.2-amd64.release.tar.xz"
                run curl -LO "https://github.com/leleliu008/uppm-package-repository-freebsd-13.2-amd64/releases/download/2025.07.21/$f"
                run bsdtar xf "$f" --strip-components=1
            done
            ;;
        *)
            run $sudo pkg install -y coreutils findutils gsed gmake

            run $sudo ln -sf /usr/local/bin/gln        bin/ln
            run $sudo ln -sf /usr/local/bin/gsed       bin/sed
            run $sudo ln -sf /usr/local/bin/gmake      bin/make
            run $sudo ln -sf /usr/local/bin/gfind      bin/find
            run $sudo ln -sf /usr/local/bin/gstat      bin/stat
            run $sudo ln -sf /usr/local/bin/gdate      bin/date
            run $sudo ln -sf /usr/local/bin/ghead      bin/head
            run $sudo ln -sf /usr/local/bin/gnproc     bin/nproc
            run $sudo ln -sf /usr/local/bin/gbase64    bin/base64
            run $sudo ln -sf /usr/local/bin/gunlink    bin/unlink
            run $sudo ln -sf /usr/local/bin/ginstall   bin/install
            run $sudo ln -sf /usr/local/bin/grealpath  bin/realpath
            run $sudo ln -sf /usr/local/bin/gsha256sum bin/sha256sum
    esac
}

__setup_openbsd() {
    run $sudo pkg_add coreutils findutils gsed gmake libarchive

    run $sudo ln -sf /usr/local/bin/gln        bin/ln
    run $sudo ln -sf /usr/local/bin/gsed       bin/sed
    run $sudo ln -sf /usr/local/bin/gmake      bin/make
    run $sudo ln -sf /usr/local/bin/gfind      bin/find
    run $sudo ln -sf /usr/local/bin/gstat      bin/stat
    run $sudo ln -sf /usr/local/bin/gdate      bin/date
    run $sudo ln -sf /usr/local/bin/ghead      bin/head
    run $sudo ln -sf /usr/local/bin/gnproc     bin/nproc
    run $sudo ln -sf /usr/local/bin/gbase64    bin/base64
    run $sudo ln -sf /usr/local/bin/gunlink    bin/unlink
    run $sudo ln -sf /usr/local/bin/ginstall   bin/install
    run $sudo ln -sf /usr/local/bin/grealpath  bin/realpath
    run $sudo ln -sf /usr/local/bin/gsha256sum bin/sha256sum
}

__setup_netbsd() {
    NETBSD_VERSION="$(uname -r)"

    case $NETBSD_VERSION in
        10.0)
            for x in 'grep-3.12' 'gsed-4.9' 'gmake-4.4.1' 'coreutils-9.4' 'findutils-4.9.0' 'bsdtar-3.8.1'
            do
                f="$x-netbsd-10.0-amd64.release.tar.xz"
                run curl --fail -LO "https://github.com/leleliu008/uppm-package-repository-netbsd-10.0-amd64/releases/download/2025.07.25/$f"
                run tar xf "$f" --strip-components=1
            done
            ;;
        9.*)
            for x in 'grep-3.12' 'gsed-4.9' 'gmake-4.4.1' 'coreutils-9.4' 'findutils-4.9.0' 'bsdtar-3.8.1'
            do
                f="$x-netbsd-9.2-amd64.release.tar.xz"
                run curl --fail -LO "https://github.com/leleliu008/uppm-package-repository-netbsd-9.2-amd64/releases/download/2025.07.23/$f"
                run tar xf "$f" --strip-components=1
            done
            ;;
        *)
            run $sudo pkgin -y update
            run $sudo pkgin -y install coreutils findutils gsed gmake bsdtar

            run $sudo ln -sf /usr/pkg/bin/gln        bin/ln
            run $sudo ln -sf /usr/pkg/bin/gsed       bin/sed
            run $sudo ln -sf /usr/pkg/bin/gmake      bin/make
            run $sudo ln -sf /usr/pkg/bin/gfind      bin/find
            run $sudo ln -sf /usr/pkg/bin/gstat      bin/stat
            run $sudo ln -sf /usr/pkg/bin/gdate      bin/date
            run $sudo ln -sf /usr/pkg/bin/ghead      bin/head
            run $sudo ln -sf /usr/pkg/bin/gnproc     bin/nproc
            run $sudo ln -sf /usr/pkg/bin/gbase64    bin/base64
            run $sudo ln -sf /usr/pkg/bin/gunlink    bin/unlink
            run $sudo ln -sf /usr/pkg/bin/ginstall   bin/install
            run $sudo ln -sf /usr/pkg/bin/grealpath  bin/realpath
            run $sudo ln -sf /usr/pkg/bin/gsha256sum bin/sha256sum
            ;;
    esac
}

__setup_macos() {
    NATIVE_PLATFORM_ARCH="$(uname -m)"

    if [ "$NATIVE_PLATFORM_ARCH" = arm64 ] ; then
        for x in 'grep-3.12' 'gsed-4.10' 'gmake-4.4.1' 'coreutils-9.9' 'findutils-4.10.0'
        do
            f="$x-MacOSX-15.0-arm64.tar.xz"
            run curl --fail -LO "https://github.com/leleliu008/uppm-package-repository-macos-15.0-arm64/releases/download/2026.08.10.1/$f"
            run bsdtar xf "$f" --strip-components=1
        done
    else
        for x in 'grep-3.11' 'gsed-4.9' 'gmake-4.4.1' 'coreutils-9.5' 'findutils-4.10.0'
        do
            f="$x-MacOSX-15.0-x86_64.release.tar.xz"
            run curl --fail -LO "https://github.com/leleliu008/uppm-package-repository-macos-15.0-x86_64/releases/download/2025.03.12/$f"
            run bsdtar xf "$f" --strip-components=1
        done
    fi
}

__setup_linux() {
    . /etc/os-release

    case $ID in
        ubuntu)
            run $sudo apt-get -y update
            run $sudo apt-get -y install curl sed vim coreutils findutils patchelf libarchive-tools make g++
            run $sudo ln -sf /usr/bin/make bin/gmake
            run $sudo ln -sf /usr/bin/sed  bin/gsed
            ;;
        alpine)
            run $sudo apk update
            run $sudo apk add sed vim coreutils findutils patchelf libarchive-tools make g++ libc-dev linux-headers
            run $sudo ln -sf /usr/bin/make bin/gmake
            run $sudo ln -sf     /bin/sed  bin/gsed
    esac
}

######################################################

export LANG='en_US.UTF-8'
export GITHUB_ACTIONS='true'

############################

unset IFS

unset sudo

[ "$(id -u)" -eq 0 ] || sudo=sudo

############################

TARGET_PLATFORM_TYPE="${2%%-*}"

install -d bin/

export PATH="$PWD/bin:$PATH"

[ -f cacert.pem ] && run export SSL_CERT_FILE="$PWD/cacert.pem"

__setup_$TARGET_PLATFORM_TYPE

######################################################

PYTHON_EDITION="${1%.*}"

PREFIX="python-$1-$2"

run $sudo install -d -g $(id -g) -o $(id -u) "$PREFIX"

run ./build.sh install "$PYTHON_EDITION" --prefix="$PREFIX"

######################################################

run mv *.sh *.c "$PREFIX/"

run cd "$PREFIX"

run ls -l

run mv python.c bin/

##############################

unset CC

CC="$(command -v cc || command -v clang || command -v gcc)" || abort 1 'C Compiler not found.'

CC="$CC -std=gnu99 -Os -flto"

if [ "$TARGET_PLATFORM_TYPE" = macos ] ; then
    CC="$CC -Wl,-S"
else
    CC="$CC -Wl,-s -static"
fi

##############################

if [ "$TARGET_PLATFORM_TYPE" = linux ] ; then
    run $CC -o elftool-print-needed      elftool-print-needed.c
    run $CC -o elftool-print-interpreter elftool-print-interpreter.c
fi

##############################

run cd bin

run ls -l

##############################

if [ "$TARGET_PLATFORM_TYPE" = macos ] ; then
    run otool   -l python3
else
    run readelf -d python3
fi

##############################

if [ "$TARGET_PLATFORM_TYPE" = linux ] ; then
    DYNAMIC_LOADER_PATH="$(../elftool-print-interpreter python3)"
    DYNAMIC_LOADER_NAME="${DYNAMIC_LOADER_PATH##*/}"

    gsed -i "s|ld-linux-x86-64\.so\.2|$DYNAMIC_LOADER_NAME|" python.c

    ##############################

    NEEDEDs="$(../elftool-print-needed python3)"

    run install -d runtime/
    run cd         runtime/

    for FILENAME in $NEEDEDs
    do
        FILEPATH="$(gcc -print-file-name="$FILENAME")"
        run cp -L "$FILEPATH" .
    done

    [ -f    "$DYNAMIC_LOADER_NAME" ] || {
        case $DYNAMIC_LOADER_NAME in
            ld-musl-*.so.1)
                run ln -s "libc.musl${DYNAMIC_LOADER_NAME#ld-musl}" "$DYNAMIC_LOADER_NAME"
        esac
    }

    run cd ..
fi

##############################

run rm python3

run $CC python.c -o python3
run $CC python.c -o python3-shim -DSCRIPT_MODE

run mv "python$PYTHON_EDITION" python3.exe

##############################

if [ -f 2to3 ] ; then
    run ln -sf 2to3-$PYTHON_EDITION 2to3
fi

for item in idle pip pydoc
do
    run ln -sf "${item}${PYTHON_EDITION}" "${item}${PYTHON_EDITION%%.*}"
done

##############################

for f in *
do
    [ -d "$f" ] && continue
    [ -L "$f" ] && continue

    X="$(head -c2 "$f")"

    if [ "$X" = '#!' ] ; then
        Y="$(head -n 1 "$f")"

        case "$Y" in
            */bin/python3*)
                run gsed -i '1c #!/usr/bin/env python3' "$f"
        esac
    fi
done

######################################################

run cd ../lib

LIBPYTHON_FILENAME="libpython$PYTHON_EDITION.a"

LIBPYTHON_FILEPATH="$(find "python$PYTHON_EDITION" -maxdepth 2 -mindepth 2 -type f -name "$LIBPYTHON_FILENAME")"

run ln -sf "../../$LIBPYTHON_FILENAME" "$LIBPYTHON_FILEPATH"

run rm -rf python$PYTHON_EDITION/test/

gsed -i '1c #!/usr/bin/env python3' "${LIBPYTHON_FILEPATH%/*}/python-config.py"

gsed -i '/^prefix=/c prefix=${pcfiledir}/../..' pkgconfig/*.pc

find . -depth -type d -name __pycache__ -exec rm -rfv {} +

run cd ..

run bin/python3 --version

run cd ..

#####################################################

run bsdtar cvaf "$PREFIX.tar.xz" "$PREFIX"
