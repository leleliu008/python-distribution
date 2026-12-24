#!/bin/sh

# Copyright (c) 2024-2026 刘富频
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     https://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
############################################################################

ARG0="$0"

set -e

unset IFS

COLOR_RED='\033[0;31m'
COLOR_GREEN='\033[0;32m'
COLOR_YELLOW='\033[0;33m'
COLOR_BLUE='\033[0;94m'
COLOR_PURPLE='\033[0;35m'
COLOR_OFF='\033[0m'

note() {
    printf '%b\n' "🔔  ${COLOR_YELLOW}$*${COLOR_OFF}" >&2
}

abort() {
    EXIT_STATUS_CODE="$1"
    shift
    printf '%b\n' "💔  ${COLOR_RED}$*${COLOR_OFF}" >&2
    exit "$EXIT_STATUS_CODE"
}

run() {
    printf '%b\n' "${COLOR_PURPLE}==>${COLOR_OFF} ${COLOR_GREEN}$*${COLOR_OFF}" >&2
    "$@"
}

isInteger() {
    case "${1#[+-]}" in
        (*[!0123456789]*) return 1 ;;
        ('')              return 1 ;;
        (*)               return 0 ;;
    esac
}

sha256sum_of_file() {
    sha256sum "$1" | cut -d ' ' -f1
}

sha256sum_of_str() {
    printf '%s\n' "$1" | sha256sum | cut -d ' ' -f1
}

wfetch() {
    unset FETCH_UTS
    unset FETCH_SHA

    unset FETCH_URL
    unset FETCH_URL_HOST
    unset FETCH_URL_FILENAME

    unset FETCH_OUTPUT_FILETYPE
    unset FETCH_OUTPUT_FILENAME
    unset FETCH_OUTPUT_FILEPATH

    unset FETCH_BUFFER_FILENAME

    unset FETCH_SHA256_EXPECTED

    ###########################################

    [ -z "$1" ] && abort 1 'wfetch <URL> <SHA256SUM> , <URL> must be non-empty.'
    [ -z "$2" ] && abort 1 'wfetch <URL> <SHA256SUM> , <SHA256SUM> must be non-empty.'

    FETCH_SHA256_EXPECTED="$2"

    ###########################################

    if [ -n "$URLMAP" ] ; then
        FETCH_URL="$("$URLMAP" "$1")"
    else
        FETCH_URL="$1"
    fi

    ###########################################

    FETCH_URL_FILENAME="${1##*/}"

    case $FETCH_URL_FILENAME in
        *.tar.gz)
            FETCH_OUTPUT_FILETYPE='tgz'
            ;;
        *.tar.xz)
            FETCH_OUTPUT_FILETYPE='txz'
            ;;
        *.tar.bz2)
            FETCH_OUTPUT_FILETYPE='tbz2'
            ;;
    esac

    ###########################################

    FETCH_OUTPUT_FILENAME="$FETCH_SHA256_EXPECTED.$FETCH_OUTPUT_FILETYPE"
    FETCH_OUTPUT_FILEPATH="$DOWNLOAD_DIR/$FETCH_OUTPUT_FILENAME"

    ###########################################

    if [ -f "$FETCH_OUTPUT_FILEPATH" ] ; then
        if [ "$(sha256sum_of_file "$FETCH_OUTPUT_FILEPATH")" = "$FETCH_SHA256_EXPECTED" ] ; then
            return 0
        fi
    fi

    ###########################################

    FETCH_UTS="$(date +%s)"

    FETCH_SHA="$(sha256sum_of_str "$FETCH_URL:$$:$FETCH_UTS")"

    FETCH_BUFFER_FILENAME="$FETCH_SHA.tmp"

    ###########################################

    unset FETCH_ARGS

    case $FETCH_TOOL_NAME in
        curl)
            FETCH_ARGS="-o $FETCH_BUFFER_FILENAME --fail --retry 20 --retry-delay 30 --location"
            ;;
        wget)
            FETCH_ARGS="-O $FETCH_BUFFER_FILENAME --timeout=60"
            ;;
        axel)
            FETCH_ARGS="-o $FETCH_BUFFER_FILENAME"
            ;;
        aria2c)
            FETCH_ARGS="-o $FETCH_BUFFER_FILENAME"
            ;;
    esac

    ###########################################

    run install -d "$DOWNLOAD_DIR"
    run cd         "$DOWNLOAD_DIR"

    ###########################################

    for i in 0 1 2 3 4
    do
        case $i in
            0)  ;;
            1)  SKIP_STEP23=

                FETCH_URL_HOST="$(printf '%s\n' "$FETCH_URL" | sed -E 's|^https?://([^/]+)/.*|\1|')"

                if [ "$FETCH_URL_HOST" != 'ftp.gnu.org' ] ; then
                    continue
                fi

                FETCH_URL="$(printf '%s\n' "$FETCH_URL" | sed 's|ftp\.gnu\.org|mirrors.kernel.org|')"

                SKIP_STEP23=1
                ;;
            2)
                if [ "$SKIP_STEP23" = 1 ] ; then
                    continue
                fi

                if [ "$FETCH_URL_HOST" = 'distfiles.macports.org' ] ; then
                    SKIP_STEP23=1
                    continue
                fi

                MACPORTS_PKGNAME="${FETCH_URL_FILENAME%-*}"
                FETCH_URL="https://distfiles.macports.org/$MACPORTS_PKGNAME/$FETCH_URL_FILENAME"
                ;;
            3)
                if [ "$SKIP_STEP23" = 1 ] ; then
                    continue
                fi

                case $MACPORTS_PKGNAME in
                    lib)FETCH_URL="https://distfiles.macports.org/${MACPORTS_PKGNAME#lib}/$FETCH_URL_FILENAME" ;;
                    *)  FETCH_URL="https://distfiles.macports.org/lib$MACPORTS_PKGNAME/$FETCH_URL_FILENAME"
                esac
                ;;
            4)  FETCH_URL="https://fossies.org/linux/misc/$FETCH_URL_FILENAME"
                ;;
        esac

        run "$FETCH_TOOL_PATH" $FETCH_ARGS "$FETCH_URL" && break
    done

    ###########################################

    if [ $? -eq 0 ] ; then
        FETCH_SHA256_ACTUAL="$(sha256sum_of_file "$FETCH_BUFFER_FILENAME")"

        if [ "$FETCH_SHA256_ACTUAL" != "$FETCH_SHA256_EXPECTED" ] ; then
            abort 1 "sha256sum mismatch.\n    expect : $FETCH_SHA256_EXPECTED\n    actual : $FETCH_SHA256_ACTUAL\n"
        fi

        run mv "$FETCH_BUFFER_FILENAME" "$FETCH_OUTPUT_FILENAME"

        run cd -
    fi
}

__fetch() {
    unset FETCH_ARGS

    case $FETCH_TOOL_NAME in
        curl)
            FETCH_ARGS="-o $2 --fail --retry 20 --retry-delay 30 --location"
            ;;
        wget)
            FETCH_ARGS="-O $2 --timeout=60"
            ;;
        axel)
            FETCH_ARGS="-o $2"
            ;;
        aria2c)
            FETCH_ARGS="-o $2"
            ;;
    esac

    if [ -n "$URLMAP" ] ; then
        FETCH_URL="$("$URLMAP" "$1")"
    else
        FETCH_URL="$1"
    fi

    run "$FETCH_TOOL_PATH" $FETCH_ARGS "$FETCH_URL"
}

############################################################################

__update_gnu_config() {
    run cd "$SESSION_DIR"

    if [ -f config.sub ] && [ -f config.guess ] ; then
        :
    else
        for i in sub guess
        do
            f="config.$i"

            __fetch "https://raw.githubusercontent.com/leleliu008/gnu-config/refs/heads/master/$f" "$f"

            run chmod +x "$f"
        done
    fi

    run cd -

    for item in sub guess
    do
        find . -type f -name "config.$item" -exec cp -vf "$SESSION_DIR/config.$item" {} \;
    done
}

configure() {
    __update_gnu_config

    run ./configure "--prefix=$PACKAGE_INSTALL_DIR" "$@" || {
        if [ -f     config.log ] ; then
            run cat config.log
        fi
        exit 1
    }

    if [ -n  "$PACKAGE_CONFIGURED" ] ; then
        eval "$PACKAGE_CONFIGURED"
    fi

    run "$GMAKE" "--jobs=$BUILD_NJOBS"
    run "$GMAKE" install
}

############################################################################

package_info_libz() {
    PACKAGE_SRC_URL='https://github.com/madler/zlib/releases/download/v1.4/zlib-1.4.tar.gz'
    PACKAGE_SRC_SHA='02dd159783677a749c04adbdd02b55b8a2bcc7e054f51b76b549199a916ad584'
    PACKAGE_INSTALL='configure --static'
}

package_info_libbz2() {
    PACKAGE_SRC_URL='https://sourceware.org/pub/bzip2/bzip2-1.0.8.tar.gz'
    PACKAGE_SRC_SHA='ab5a03176ee106d3f0fa90e381da478ddae405918153cca248e682cd0c4a2269'
    PACKAGE_INSTALL='
    for f in blocksort.c huffman.c crctable.c randtable.c compress.c decompress.c bzlib.c
    do
        o="${f%.c}.o"
        run "$CC" -c $CFLAGS $CPPFLAGS -D_FILE_OFFSET_BITS=64 -o "$o" "$f"
    done

    run "$AR" crs libbz2.a *.o

    run install -d     "$PACKAGE_INSTALL_DIR/include/"
    run install -d     "$PACKAGE_INSTALL_DIR/lib/"
    run cp -L bzlib.h  "$PACKAGE_INSTALL_DIR/include/"
    run cp -L libbz2.a "$PACKAGE_INSTALL_DIR/lib/"
    '
}

package_info_libexpat() {
    PACKAGE_SRC_URL='https://github.com/libexpat/libexpat/releases/download/R_2_10_0/expat-2.10.0.tar.xz'
    PACKAGE_SRC_SHA='c624ba2998fc65df1163a49641ff3f9ab73138b11641d92c86bee0fb01b1bc7f'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --without-xmlwf --without-tests --without-examples --without-docbook'
}

package_info_liblzma() {
    PACKAGE_SRC_URL='https://github.com/tukaani-project/xz/releases/download/v5.8.3/xz-5.8.3.tar.gz'
    PACKAGE_SRC_SHA='3d3a1b973af218114f4f889bbaa2f4c037deaae0c8e815eec381c3d546b974a0'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --disable-nls --enable-largefile --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo --disable-lzma-links --disable-scripts --disable-doc'
}

package_info_libzstd() {
    PACKAGE_SRC_URL='https://github.com/meta/zstd/archive/refs/tags/v1.6.0.tar.gz'
    PACKAGE_SRC_SHA='289bb207935e5b4f241239f9832e665fa6b9636c3f87f479e125371e13842b8e'
    PACKAGE_INSTALL='
if [ "$NATIVE_PLATFORM_TYPE" = midnightbsd ] ; then
    export INSTALL_OS_LIST=MidnightBSD
fi

run cd lib
run "$GMAKE" V=1 clean
run "$GMAKE" V=1 libzstd.a-mt
run "$GMAKE" V=1 install-static install-includes DESTDIR= PREFIX="$PACKAGE_INSTALL_DIR"'
}

package_info_libgdbm() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/gdbm/gdbm-1.26.tar.gz'
    PACKAGE_SRC_SHA='6a24504a14de4a744103dcb936be976df6fbe88ccff26065e54c1c47946f4a5e'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --disable-nls --enable-largefile --enable-libgdbm-compat --without-readline'
    PACKAGE_DOTWEAK='run ln -s ndbm.h include/gdbm-ndbm.h'
}

package_info_libsqlite3() {
    PACKAGE_SRC_URL='https://www.sqlite.org/2026/sqlite-autoconf-3550000.tar.gz'
    PACKAGE_SRC_SHA='1d9c4569215c99f8e8e1c4a8aa405a89105de45bb1ce010a6bfba9dfa74049e8'
    PACKAGE_DEP_LIB='libz'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --enable-largefile --disable-editline --disable-readline'
}

package_info_libffi() {
    PACKAGE_SRC_URL='https://github.com/libffi/libffi/releases/download/v3.5.2/libffi-3.5.2.tar.gz'
    PACKAGE_SRC_SHA='f3a3082a23b37c293a4fcd1053147b371f2ff91fa7ea1b2a52e335676bac82dc'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --disable-docs --disable-symvers'
}

package_info_libiconv() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/libiconv/libiconv-1.19.tar.gz'
    PACKAGE_SRC_SHA='88dd96a8c0464eca144fc791ae60cd31cd8ee78321e67397e25fc095c4a19aa6'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --enable-extra-encodings'
}

package_info_libintl() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/gettext/gettext-0.26.tar.gz'
    PACKAGE_SRC_SHA='39acf4b0371e9b110b60005562aace5b3631fed9b1bb9ecccfc7f56e58bb1d7f'
    PACKAGE_DEP_LIB='libiconv'
    PACKAGE_INSTALL='run cd gettext-runtime && configure --disable-dependency-tracking --enable-static --disable-shared --disable-libasprintf --disable-nls --disable-csharp --disable-java --enable-c++ --enable-nls --with-included-gettext --with-libiconv-prefix="$AUX_INSTALL_DIR"'
}

package_info_libtirpc() {
    PACKAGE_SRC_URL='https://downloads.sourceforge.net/project/libtirpc/libtirpc/1.3.5/libtirpc-1.3.5.tar.bz2'
    PACKAGE_SRC_SHA='9b31370e5a38d3391bf37edfa22498e28fe2142467ae6be7a17c9068ec0bf12f'
    PACKAGE_DEP_LIB='libz'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --enable-ipv6 --disable-gssapi'
    PACKAGE_DOPATCH='
run install -d "$AUX_INCLUDE_DIR/sys"
__fetch "https://raw.githubusercontent.com/leleliu008/sys-queue.h/v1/sys-queue.h" "$AUX_INCLUDE_DIR/sys/queue.h"
'
}

package_info_libnsl() {
    PACKAGE_SRC_URL='https://github.com/thkukuk/libnsl/releases/download/v2.0.1/libnsl-2.0.1.tar.xz'
    PACKAGE_SRC_SHA='5c9e470b232a7acd3433491ac5221b4832f0c71318618dc6aa04dd05ffcd8fd9'
    PACKAGE_DEP_LIB='libtirpc libintl'
    PACKAGE_DOPATCH='export CPPFLAGS="$CPPFLAGS -I$AUX_INCLUDE_DIR/tirpc"'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared'
}

package_info_libopenssl() {
    PACKAGE_SRC_URL='https://github.com/openssl/openssl/releases/download/openssl-3.5.9/openssl-3.5.9.tar.gz'
    PACKAGE_SRC_SHA='603f5602e2eef00d77fbd429d34dcd5822bb301757a1bc9cdb24c670f1eb859a'
    PACKAGE_DEP_AUX='perl'
    PACKAGE_INSTALL='
if [ "$NATIVE_PLATFORM_ARCH" = armv7l ] ; then
    gsed -i "s|armv7-a|armv7-a+fp|g" util/perl/OpenSSL/config.pm
fi

if [ "$NATIVE_PLATFORM_TYPE" = midnightbsd ] ; then
    OPENSSL_TARGET=BSD-x86_64
else
    OPENSSL_TARGET=
fi

run ./config "--prefix=$PACKAGE_INSTALL_DIR" no-shared no-tests no-ssl3 no-ssl3-method no-zlib --libdir=lib --openssldir=/etc/ssl $OPENSSL_TARGET
run perl configdata.pm --dump
run "$GMAKE" build_libs "--jobs=$BUILD_NJOBS"
run "$GMAKE" install_dev'
    # https://github.com/openssl/openssl/blob/master/INSTALL.md
}

package_info_libncurses() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/ncurses/ncurses-6.6.tar.gz'
    PACKAGE_SRC_SHA='355b4cbbed880b0381a04c46617b7656e362585d52e9cf84a67e2009b749ff11'
    PACKAGE_DOPATCH='
unset TERMINFO
export LDCONFIG=true'
    PACKAGE_INSTALL='configure \
        --with-pkg-config-libdir="$PACKAGE_INSTALL_DIR/lib/pkgconfig" \
        --without-ada \
        --without-tests \
        --without-debug \
        --without-shared \
        --without-valgrind \
        --enable-const \
        --enable-widec \
        --enable-termcap \
        --enable-warnings \
        --enable-pc-files \
        --enable-ext-mouse \
        --enable-ext-colors \
        --disable-stripping \
        --disable-assertions \
        --disable-gnat-projects \
        --disable-echo'
    PACKAGE_DOTWEAK='
for f in curses.h ncurses.h form.h menu.h panel.h term.h termcap.h
do
    ln -s "ncursesw/$f" "include/$f"
done

for item in libncurses libpanel libmenu libform
do
    ln -s "${item}w.a" "lib/${item}.a"
done

ln -s libncurses.a    lib/libtermcap.a
ln -s libncurses++w.a lib/libncurses++.a

ln -s ncursesw.pc lib/pkgconfig/ncurses.pc'
}

package_info_libedit() {
    PACKAGE_SRC_URL='https://thrysoee.dk/editline/libedit-20260512-3.1.tar.gz'
    PACKAGE_SRC_SHA='432d5e7ea8b0116dd39f2eca7bc11d0eed77faa6b77ea526ace89907c23ea4a0'
    PACKAGE_DEP_LIB='libncurses'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-static --disable-shared --disable-examples'
    PACKAGE_DOTWEAK='run ln -s libedit.a lib/libreadline.a'
}

package_info_libuuid() {
    PACKAGE_SRC_URL='https://mirrors.edge.kernel.org/pub/linux/utils/util-linux/v2.42/util-linux-2.42.4.tar.xz'
    PACKAGE_SRC_SHA='fbd62a100ab7bb8746ba0661255c3c48185b1e9021507c624da01fbc696330ec'
    PACKAGE_DEP_AUX='automake libtool'
    PACKAGE_INSTALL='configure \
        --without-python \
        --without-systemd \
        --enable-widechar \
        --enable-libuuid \
        --enable-static \
        --disable-shared \
        --disable-all-programs \
        --disable-bash-completion \
        --disable-use-tty-group \
        --disable-chfn-chsh \
        --disable-login \
        --disable-su \
        --disable-runuser \
        --disable-makeinstall-chown \
        --disable-makeinstall-setuid'
    PACKAGE_DOTWEAK='run ln -s uuid/uuid.h include/uuid.h'
}

package_info_tree() {
    PACKAGE_SRC_URL='https://github.com/Old-Man-Programmer/tree/archive/refs/tags/2.3.2.tar.gz'
    PACKAGE_SRC_SHA='22cf32e84e3eb508d97a9e991c2c3cc006b9dcf4afed201d96311c5c57d08fcf'
    PACKAGE_INSTALL='
run "$GMAKE" clean
run "$GMAKE"
run "$GMAKE" install PREFIX="$PACKAGE_INSTALL_DIR" MANDIR="$PACKAGE_INSTALL_DIR/share/man"'
}

package_info_perl() {
    PACKAGE_SRC_URL='https://www.cpan.org/src/5.0/perl-5.42.2.tar.xz'
    PACKAGE_SRC_SHA='0a585eeb9e363c0f80482ddb3571625250c2c86aeb408853e8ea50805cfb14bb'

    #PACKAGE_SRC_URL='https://www.cpan.org/src/5.0/perl-5.44.0.tar.xz'
    #PACKAGE_SRC_SHA='505cf43912e9480495c344c70260452e32aa2a73c546a026b3f100053b23ce91'
    PACKAGE_INSTALL='
run ./Configure "-Dprefix=$PACKAGE_INSTALL_DIR" -Dman1dir=none -Dman3dir=none -des -Dmake=gmake -Duselargefiles -Duseshrplib -Dusethreads -Dusenm=false -Dusedl=true
run "$GMAKE" "--jobs=$BUILD_NJOBS"
run "$GMAKE" install'
}

package_info_autoconf() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/autoconf/autoconf-2.73.tar.gz'
    PACKAGE_SRC_SHA='259ddfa3bddc799cfb81489cc0f17dfdf1bd6d1505dda53c0f45ff60d6a4f9a7'
    PACKAGE_DEP_AUX='perl gm4'
    PACKAGE_INSTALL='configure'
}

package_info_automake() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/automake/automake-1.20.tar.xz'
    PACKAGE_SRC_SHA='f6f34dad4cbe395715762b0710f7c511e39bd5cf777e6b95818ccbecf7714248'
    PACKAGE_DEP_AUX='autoconf'
    PACKAGE_INSTALL='configure'
}

package_info_libtool() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/libtool/libtool-2.5.4.tar.xz'
    PACKAGE_SRC_SHA='f81f5860666b0bc7d84baddefa60d1cb9fa6fceb2398cc3baca6afaa60266675'
    PACKAGE_INSTALL='configure --disable-ltdl-install'
    PACKAGE_DEP_AUX='gm4'
    PACKAGE_DOTWEAK='
run ln -s libtool    bin/glibtool
run ln -s libtoolize bin/glibtoolize
'
}

package_info_gm4() {
    PACKAGE_SRC_URL='https://ftp.gnu.org/gnu/m4/m4-1.4.21.tar.xz'
    PACKAGE_SRC_SHA='f25c6ab51548a73a75558742fb031e0625d6485fe5f9155949d6486a2408ab66'
    PACKAGE_INSTALL='configure'
}

package_info_libxcrypt() {
    PACKAGE_SRC_URL='https://github.com/besser82/libxcrypt/releases/download/v4.5.2/libxcrypt-4.5.2.tar.xz'
    PACKAGE_SRC_SHA='71513a31c01a428bccd5367a32fd95f115d6dac50fb5b60c779d5c7942aec071'
    PACKAGE_DEP_AUX='perl'
    PACKAGE_DOPATCH='export LDFLAGS="-static $LDFLAGS"'
    PACKAGE_INSTALL='configure --disable-dependency-tracking --enable-obsolete-api=glibc --disable-xcrypt-compat-files --disable-failure-tokens --disable-valgrind'
}

package_info_python3() {
    case $PYTHON_EDITION in
        3.15)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.15.3/Python-3.15.3.tgz'
            PACKAGE_SRC_SHA='c2ff884704a084b8c9ef7b63f4ab2f1c533901fad36be52cfac6835be8e6baf6'
            ;;
        3.14)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.14.11/Python-3.14.11.tgz'
            PACKAGE_SRC_SHA='f5ef0f2eee3292c1f4bc08318f5325fa1fbb050d1f1182ec44f261492281a1c4'
            ;;
        3.13)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.13.15/Python-3.13.15.tgz'
            PACKAGE_SRC_SHA='c28d9d213c09b5b5ab2c29812950e12f746999e099b82894231be954b26baed9'
            ;;
        3.12)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.12.14/Python-3.12.14.tgz'
            PACKAGE_SRC_SHA='6c6df908d2c3fd24e6d76869e92542abd0f33aec9dfc18df8875f89660286d43'
            ;;
        3.11)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.11.16/Python-3.11.16.tgz'
            PACKAGE_SRC_SHA='6c0bd76ab0ec7d94ed400b1497f01ac6c7751c8822615ee0855a3eb2d893ea76'
            ;;
        3.10)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.10.21/Python-3.10.21.tgz'
            PACKAGE_SRC_SHA='f276987f06270ae6c1fb4da620bd105edf78c31368c2f7e85e6c1d51c560b04b'
            ;;
        3.9)
            PACKAGE_SRC_URL='https://www.python.org/ftp/python/3.9.25/Python-3.9.25.tgz'
            PACKAGE_SRC_SHA='00e07d7c0f2f0cc002432d1ee84d2a40dae404a99303e3f97701c10966c91834'
            ;;
        *)  abort 1 "unsupported python edition: $PYTHON_EDITION"
    esac

    PACKAGE_DEP_LIB='libz libbz2 liblzma libzstd libgdbm libedit libexpat libsqlite3 libffi libopenssl'

    case $NATIVE_PLATFORM_TYPE in
        darwin) PACKAGE_DEP_LIB="$PACKAGE_DEP_LIB libuuid" ;;
         linux) PACKAGE_DEP_LIB="$PACKAGE_DEP_LIB libuuid libnsl libxcrypt" ;;
    esac

    PACKAGE_INSTALL='configure --with-system-expat --with-system-ffi --with-readline=editline --with-openssl=$PACKAGE_INSTALL_DIR --with-ensurepip=yes --with-lto --enable-ipv6 --enable-static --disable-shared --enable-largefile --disable-option-checking --disable-nls --disable-debug --enable-loadable-sqlite-extensions --disable-profiling py_cv_module__tkinter=disabled ac_cv_search_dbm_open=-lgdbm_compat'

    PACKAGE_DOPATCH='
unset PYTHONHOME
unset PYTHONPATH

export MODULE_BUILDTYPE=static

export CPPFLAGS="$CPPFLAGS -I$AUX_INCLUDE_DIR/tirpc"

export ZLIB_CFLAGS="-I$AUX_INCLUDE_DIR"
export ZLIB_LIBS="-L$AUX_LIBRARY_DIR -lz"

export BZIP2_CFLAGS="-I$AUX_INCLUDE_DIR"
export BZIP2_LIBS="-L$AUX_LIBRARY_DIR -lbz2"

export LIBLZMA_CFLAGS="-I$AUX_INCLUDE_DIR"
export LIBLZMA_LIBS="-L$AUX_LIBRARY_DIR -llzma"

export LIBZSTD_CFLAGS="-I$AUX_INCLUDE_DIR"
export LIBZSTD_LIBS="-L$AUX_LIBRARY_DIR -lzstd -lpthread"

export LIBSQLITE3_CFLAGS="-I$AUX_INCLUDE_DIR"
export LIBSQLITE3_LIBS="-L$AUX_LIBRARY_DIR -lsqlite3 -lpthread"

case $NATIVE_PLATFORM_TYPE in
    darwin)
        export LIBUUID_CFLAGS="-I$AUX_INCLUDE_DIR"
        export LIBUUID_LIBS="-L$AUX_LIBRARY_DIR -luuid"

        unset  LIBCRYPT_CFLAGS
        unset  LIBCRYPT_LIBS

        unset  LIBNSL_CFLAGS
        unset  LIBNSL_LIBS

        LDFLAGS2="$LDFLAGS"
        LDFLAGS=

        # https://github.com/python/cpython/issues/68731
        for flag in $LDFLAGS2
        do
            case $flag in
                -flto)  ;;
                *)      LDFLAGS="$LDFLAGS $flag"
            esac
        done
        ;;
     linux)
        export LIBCRYPT_CFLAGS="-I$AUX_INCLUDE_DIR"
        export LIBCRYPT_LIBS="-L$AUX_LIBRARY_DIR -lcrypt"

        export LIBUUID_CFLAGS="-I$AUX_INCLUDE_DIR"
        export LIBUUID_LIBS="-L$AUX_LIBRARY_DIR -luuid"

        export LIBNSL_CFLAGS="-I$AUX_INCLUDE_DIR"
        export LIBNSL_LIBS="-L$AUX_LIBRARY_DIR -lnsl -ltirpc"
        ;;
    dragonfly)
        export LIBCRYPT_CFLAGS="-I$AUX_INCLUDE_DIR"
        export LIBCRYPT_LIBS="-L$AUX_LIBRARY_DIR -lcrypt"

        unset  LIBUUID_CFLAGS
        unset  LIBUUID_LIBS

        unset  LIBNSL_CFLAGS
        unset  LIBNSL_LIBS

        # python-3.13
        gsed -i "s|int clk_id = PyLong_AsInt|long clk_id = PyLong_AsLong|" Modules/timemodule.c
        ;;
    netbsd)
        export LIBCRYPT_CFLAGS="-I$AUX_INCLUDE_DIR"
        export LIBCRYPT_LIBS="-L$AUX_LIBRARY_DIR -lcrypt"

        unset  LIBUUID_CFLAGS
        unset  LIBUUID_LIBS

        unset  LIBNSL_CFLAGS
        unset  LIBNSL_LIBS
        ;;
    openbsd)
        export LLVM_AR=/usr/bin/ar

        unset  LIBCRYPT_CFLAGS
        unset  LIBCRYPT_LIBS

        unset  LIBUUID_CFLAGS
        unset  LIBUUID_LIBS

        unset  LIBNSL_CFLAGS
        unset  LIBNSL_LIBS
        ;;
    *)  unset  LIBCRYPT_CFLAGS
        unset  LIBCRYPT_LIBS

        unset  LIBUUID_CFLAGS
        unset  LIBUUID_LIBS

        unset  LIBNSL_CFLAGS
        unset  LIBNSL_LIBS
esac

export LIBEDIT_CFLAGS="-I$AUX_INCLUDE_DIR"
export LIBEDIT_LIBS="-L$AUX_LIBRARY_DIR -ledit -lncurses"

export LIBFFI_CFLAGS="-I$AUX_INCLUDE_DIR"
export LIBFFI_LIBS="-L$AUX_LIBRARY_DIR -lffi"

export GDBM_CFLAGS="-I$AUX_INCLUDE_DIR"
export GDBM_LIBS="-L$AUX_LIBRARY_DIR -lgdbm_compat -lgdbm"

export OPENSSL_INCLUDES="-I$AUX_INCLUDE_DIR"
export OPENSSL_LDFLAGS="-L$AUX_LIBRARY_DIR"
export OPENSSL_LIBS="-lssl -lcrypto -lpthread"

unset LIBMPDEC_CFLAGS
unset LIBMPDEC_LIBS

unset TCLTK_CFLAGS
unset TCLTK_LIBS

unset X11_CFLAGS
unset X11_LIBS

if [ "$NATIVE_PLATFORM_TYPE" = linux ] ; then
    export LIBS="-lm -ldl"
else
    export LIBS="-lm"
fi

if [ "$NATIVE_PLATFORM_TYPE" = midnightbsd ] ; then
    gsed -i "s|DragonFly|MidnightBSD|g" configure
fi

gsed -i "s|-lgdbm_compat|-lgdbm_compat -lgdbm|" configure
'

    PACKAGE_CONFIGURED='
if [ -f     config.log ] ; then
    run cat config.log
fi

gsed -i -e "s|#@MODULE_.*_TRUE@||" -e "/^_testinternalcapi/d" -e "/^_dbm/s|$| -DUSE_GDBM_COMPAT -lgdbm_compat -lgdbm|" -e "/^_ctypes/s|$| -lffi|" -e "/^readline/s|$| -ledit -lncurses|" Modules/Setup.stdlib

run cp Modules/Setup.stdlib Modules/Setup.local

case $NATIVE_PLATFORM_TYPE in
    linux) gsed -i "/^_locale/s|$| -lintl -liconv|" Modules/Setup.bootstrap
esac
'
}

package_info_unset() {
    unset PACKAGE_SRC_URL
    unset PACKAGE_SRC_SHA

    unset PACKAGE_DEP_LIB
    unset PACKAGE_DEP_AUX

    unset PACKAGE_DOPATCH
    unset PACKAGE_INSTALL
    unset PACKAGE_DOTWEAK
    unset PACKAGE_CONFIGURED
}

install_the_given_package() {
    [ -z "$1" ] && abort 1 'install_the_given_package <PACKAGE-NAME> , <PACKAGE-NAME> is unspecified.'

    package_info_unset
    package_info_$1

    ##############################

    for PACKAGE_DEPENDENCY in $PACKAGE_DEP_LIB $PACKAGE_DEP_AUX
    do
        (install_the_given_package "$PACKAGE_DEPENDENCY")
    done

    ##############################

    if [ "$1" = python3 ] ; then
        PACKAGE_INSTALL_DIR="$PYTHON_INSTALL_DIR"
    else
        PACKAGE_INSTALL_DIR="$AUX_INSTALL_DIR"
    fi

    ##############################

    if [ -f "$PACKAGE_INSTALL_DIR/$1.yml" ] ; then
        note "package '$1' already has been installed, skipped."
        return 0
    else
        note "package '$1' is being installed."
    fi

    ##############################

    wfetch "$PACKAGE_SRC_URL" "$PACKAGE_SRC_SHA"

    ##############################

    PACKAGE_WORKING_DIR="$SESSION_DIR/$1"

    ##############################

    run install -d "$PACKAGE_WORKING_DIR/src"
    run cd         "$PACKAGE_WORKING_DIR/src"

    ##############################

    run "$TAR" xf "$FETCH_OUTPUT_FILEPATH" --strip-components=1 --no-same-owner

    ##############################

    if [ -n  "$PACKAGE_DOPATCH" ] ; then
        eval "$PACKAGE_DOPATCH"
    fi

    ##############################

    if [ "$DUMP_ENV" = 1 ] ; then
        run export -p
    fi

    ##############################

    if [ -n  "$PACKAGE_INSTALL" ] ; then
        eval "$PACKAGE_INSTALL"
    else
        abort 1 "PACKAGE_INSTALL variable is not set for package '$1'"
    fi

    ##############################

    run cd "$PACKAGE_INSTALL_DIR"

    ##############################

    if [ -n  "$PACKAGE_DOTWEAK" ] ; then
        eval "$PACKAGE_DOTWEAK"
    fi

    ##############################

    run cd "$PACKAGE_INSTALL_DIR"

    ##############################

    PACKAGE_INSTALL_UTS="$(date +%s)"

    cat > "$1.yml" <<EOF
src-url: $PACKAGE_SRC_URL
src-sha: $PACKAGE_SRC_SHA
dep-pkg: $PACKAGE_DEP_PKG
install: $PACKAGE_INSTALL
builtat: $PACKAGE_INSTALL_UTS
prefix:  $PACKAGE_INSTALL_DIR
EOF

    ##############################

    cat > toolchain.yml <<EOF
cc: $CC
ar: $AR
ranlib: $RANLIB
profile: $PROFILE
ccflags: $CFLAGS
ldflags: $LDFLAGS
EOF

    ##############################

    run tree --dirsfirst -L 3 .
}

############################################################################

show_config() {
    package_info_unset
    package_info_$1

    cat <<EOF
$1:
    src-url: $PACKAGE_SRC_URL
    src-sha: $PACKAGE_SRC_SHA

EOF

    for DEP_PKG_NAME in $PACKAGE_DEP_LIB
    do
        (show_config "$DEP_PKG_NAME")
    done
}

############################################################################

help() {
    printf '%b\n' "\
${COLOR_GREEN}A self-contained and relocatable CPython distribution builder${COLOR_OFF}

${COLOR_GREEN}$ARG0 --help${COLOR_OFF}
${COLOR_GREEN}$ARG0 -h${COLOR_OFF}
    show help of this command.

${COLOR_GREEN}$ARG0 config${COLOR_OFF}
    show config.

${COLOR_GREEN}$ARG0 install <PYTHON-EDITION> [OPTIONS]${COLOR_OFF}
    Influential environment variables: TAR, GMAKE, CC, CXX, AS, LD, AR, RANLIB, CFLAGS, CXXFLAGS, CPPFLAGS, LDFLAGS

    PYTHON-EDITION: 3.15, 3.14, 3.13, 3.12, 3.11, 3.10 3.9

    OPTIONS:
        ${COLOR_BLUE}--prefix=<DIR>${COLOR_OFF}
            specify where to be installed into.

        ${COLOR_BLUE}--session-dir=<DIR>${COLOR_OFF}
            specify the session directory.

        ${COLOR_BLUE}--download-dir=<DIR>${COLOR_OFF}
            specify the download directory.

        ${COLOR_BLUE}--profile=<debug|release>${COLOR_OFF}
            specify the build profile.

            debug:
                  CFLAGS: -O0 -g
                CXXFLAGS: -O0 -g

            release:
                  CFLAGS: -Os
                CXXFLAGS: -Os
                CPPFLAGS: -DNDEBUG
                 LDFLAGS: -flto -Wl,-s

        ${COLOR_BLUE}-j <N>${COLOR_OFF}
            specify the number of jobs you can run in parallel.

        ${COLOR_BLUE}-E${COLOR_OFF}
            export compile_commands.json

        ${COLOR_BLUE}-K${COLOR_OFF}
            keep the session directory even if this packages are successfully installed.

        ${COLOR_BLUE}-x${COLOR_OFF}
            debug current running shell.

        ${COLOR_BLUE}-q${COLOR_OFF}
            silent mode. no any messages will be output to terminal.

        ${COLOR_BLUE}-v${COLOR_OFF}
            verbose mode. many messages will be output to terminal.

            This option is equivalent to -v-* options all are supplied.

        ${COLOR_BLUE}-vv${COLOR_OFF}
            very verbose mode. many many messages will be output to terminal.

            This option is equivalent to -v-* options all are supplied.

        ${COLOR_BLUE}-v-env${COLOR_OFF}
            show all environment variables before starting to build.

        ${COLOR_BLUE}-v-http${COLOR_OFF}
            show http request/response.

        ${COLOR_BLUE}-v-gmake${COLOR_OFF}
            pass V=1 argument to gmake command.

        ${COLOR_BLUE}-v-cc${COLOR_OFF}
            pass -v argument to the C/C++ compiler.

        ${COLOR_BLUE}-v-ld${COLOR_OFF}
            pass -v argument to the linker.
"
}

############################################################################

inspect_install_arguments() {
    unset PROFILE

    unset LOG_LEVEL

    unset BUILD_NJOBS

    unset ENABLE_LTO

    unset KEEP_SESSION_DIR

    unset EXPORT_COMPILE_COMMANDS_JSON

    unset CREATE_FULLY_STATICALLY_LINKED_EXECUTABLE

    unset SPECIFIED_PACKAGE_LIST

    unset SESSION_DIR
    unset DOWNLOAD_DIR
    unset PACKAGE_INSTALL_DIR

    unset DUMP_ENV
    unset DUMP_HTTP

    unset VERBOSE_GMAKE

    unset DEBUG_CC
    unset DEBUG_LD

    case $1 in
        3.1[0-5])
            ;;
        3.9);;
        *)  abort 1 "unsupported python edition: $1"
    esac

    PYTHON_EDITION="$1"

    shift

    while [ -n "$1" ]
    do
        case $1 in
            -x) set -x ;;
            -q) LOG_LEVEL=0 ;;
            -v) LOG_LEVEL=2

                DUMP_ENV=1
                DUMP_HTTP=1

                VERBOSE_GMAKE=1
                ;;
            -vv)LOG_LEVEL=3

                DUMP_ENV=1
                DUMP_HTTP=1

                VERBOSE_GMAKE=1

                DEBUG_CC=1
                DEBUG_LD=1
                ;;
            -v-env)
                DUMP_ENV=1
                ;;
            -v-http)
                DUMP_HTTP=1
                ;;
            -v-gmake)
                VERBOSE_GMAKE=1
                ;;
            -v-cc)
                DEBUG_CC=1
                ;;
            -v-ld)
                DEBUG_LD=1
                ;;
            --profile=*)
                PROFILE="${1#*=}"
                ;;
            --session-dir=*)
                SESSION_DIR="${1#*=}"

                case $SESSION_DIR in
                    /*) ;;
                    *)  SESSION_DIR="$PWD/$SESSION_DIR"
                esac
                ;;
            --download-dir=*)
                DOWNLOAD_DIR="${1#*=}"

                case $DOWNLOAD_DIR in
                    /*) ;;
                    *)  DOWNLOAD_DIR="$PWD/$DOWNLOAD_DIR"
                esac
                ;;
            --prefix=*)
                PACKAGE_INSTALL_DIR="${1#*=}"

                case $PACKAGE_INSTALL_DIR in
                    /*) ;;
                    *)  PACKAGE_INSTALL_DIR="$PWD/$PACKAGE_INSTALL_DIR"
                esac
                ;;
            --static)
                CREATE_FULLY_STATICALLY_LINKED_EXECUTABLE=1
                ;;
            -j) shift
                isInteger "$1" || abort 1 "-j <N>, <N> must be an integer."
                BUILD_NJOBS="$1"
                ;;
            -K) KEEP_SESSION_DIR=1 ;;
            -E) EXPORT_COMPILE_COMMANDS_JSON=1 ;;

            -*) abort 1 "unrecognized option: $1"
                ;;
            *)  SPECIFIED_PACKAGE_LIST="$SPECIFIED_PACKAGE_LIST $1"
        esac
        shift
    done

    #########################################################################################

    : ${PROFILE:=release}
    : ${ENABLE_LTO:=1}

    : ${SESSION_DIR:="$HOME/.xbuilder/run/$$"}
    : ${DOWNLOAD_DIR:="$HOME/.xbuilder/downloads"}
    : ${PACKAGE_INSTALL_DIR:="$HOME/.xbuilder/installed/python3"}

    PYTHON_INSTALL_DIR="$PACKAGE_INSTALL_DIR"

    #########################################################################################

    AUX_INSTALL_DIR="$SESSION_DIR/auxroot"
    AUX_INCLUDE_DIR="$AUX_INSTALL_DIR/include"
    AUX_LIBRARY_DIR="$AUX_INSTALL_DIR/lib"

    #########################################################################################

    export PATH="$AUX_INSTALL_DIR/bin:$PATH"

    #########################################################################################

    NATIVE_PLATFORM_TYPE="$(uname -s | tr A-Z a-z)"
    NATIVE_PLATFORM_ARCH="$(uname -m)"

    #########################################################################################

    if [ -z "$BUILD_NJOBS" ] ; then
        if [ "$NATIVE_PLATFORM_TYPE" = darwin ] ; then
            NATIVE_PLATFORM_NCPU="$(sysctl -n machdep.cpu.thread_count)"
        else
            NATIVE_PLATFORM_NCPU="$(nproc)"
        fi

        BUILD_NJOBS="$NATIVE_PLATFORM_NCPU"
    fi

    #########################################################################################

    if [ "$LOG_LEVEL" = 0 ] ; then
        exec 1>/dev/null
        exec 2>&1
    else
        if [ -z "$LOG_LEVEL" ] ; then
            LOG_LEVEL=1
        fi
    fi

    #########################################################################################

    FETCH_TOOL_PATH="$(command -v curl || command -v wget || command -v axel || command -v aria2c)" || abort 1 'none of curl, wget, axel, aria2c command was found.'

    FETCH_TOOL_NAME="${FETCH_TOOL_PATH##*/}"

    TAR="$(command -v bsdtar || command -v gtar || command -v tar)" || abort 1 'none of bsdtar, gtar, tar command was found.'

    GMAKE="$(command -v gmake || command -v make)" || abort 1 'command not found: gmake'

    #########################################################################################

    unset CC_ARGS
    unset PP_ARGS
    unset LD_ARGS
    unset SYSROOT

    if [ "$NATIVE_PLATFORM_TYPE" = darwin ] ; then
        [ -z "$CC"      ] &&      CC="$(xcrun --sdk macosx --find clang)"
        [ -z "$AR"      ] &&      AR="$(xcrun --sdk macosx --find ar)"
        [ -z "$RANLIB"  ] &&  RANLIB="$(xcrun --sdk macosx --find ranlib)"
        [ -z "$SYSROOT" ] && SYSROOT="$(xcrun --sdk macosx --show-sdk-path)"

        [ -z "$MACOSX_DEPLOYMENT_TARGET" ] && {
            NATIVE_PLATFORM_VERS="$(sw_vers -productVersion)"
            MACOSX_DEPLOYMENT_TARGET="${NATIVE_PLATFORM_VERS%.*}"
        }

        install -d "$SESSION_DIR"

        WRAPPER_CC="$SESSION_DIR/wrapper-cc"

        tee "$WRAPPER_CC" <<EOF
#!/bin/sh
exec $CC -isysroot $SYSROOT -mmacosx-version-min=$MACOSX_DEPLOYMENT_TARGET -arch $NATIVE_PLATFORM_ARCH -Qunused-arguments "\$@"
EOF
        chmod +x "$WRAPPER_CC"
        export CC="$WRAPPER_CC"
    else
        [ -z "$CC" ] && {
             CC="$(command -v clang || command -v gcc || command -v cc)" || abort 1 'C Compiler not found.'
        }

        [ -z "$AR" ] && {
            AR="$(command -v ar)" || abort 1 'command not found: ar'
        }

        [ -z "$RANLIB" ] && {
            RANLIB="$(command -v ranlib)" || abort 1 'command not found: ranlib'
        }

        # https://gcc.gnu.org/onlinedocs/gcc/Link-Options.html
        LD_ARGS='-Wl,--as-needed'
    fi

    #########################################################################################

    CC_ARGS='-fPIC'

    CPP="$CC -E"

    #########################################################################################

    [ "$DEBUG_CC" = 1 ] && CC_ARGS="$CC_ARGS -v"
    [ "$DEBUG_LD" = 1 ] && LD_ARGS="$LD_ARGS -Wl,-v"

    case $PROFILE in
        debug)
            CC_ARGS="$CC_ARGS -O0 -g"
            ;;
        release)
            CC_ARGS="$CC_ARGS -Os"

            if [ "$ENABLE_LTO" = 1 ] ; then
                LD_ARGS="$LD_ARGS -flto"
            fi

            if [ "$NATIVE_PLATFORM_TYPE" = darwin ] ; then
                LD_ARGS="$LD_ARGS -Wl,-S"
            else
                LD_ARGS="$LD_ARGS -Wl,-s"
            fi
    esac

    case $NATIVE_PLATFORM_TYPE in
         netbsd) LD_ARGS="$LD_ARGS -lpthread" ;;
        openbsd) LD_ARGS="$LD_ARGS -lpthread" ;;
        freebsd) LD_ARGS="$LD_ARGS -lrt" ;;
        midnightbsd) LD_ARGS="$LD_ARGS -lrt" ;;
    esac

    #########################################################################################

    if [ -z "$CFLAGS" ] ; then
        CFLAGS="$CC_ARGS"
    else
        CFLAGS="$CC_ARGS $CFLAGS"
    fi

    if [ -z "$CPPFLAGS" ] ; then
        CPPFLAGS="$PP_ARGS"
    else
        CPPFLAGS="$PP_ARGS $CPPFLAGS"
    fi

    if [ -z "$LDFLAGS" ] ; then
        LDFLAGS="$LD_ARGS"
    else
        LDFLAGS="$LD_ARGS $LDFLAGS"
    fi

    CPPFLAGS="-I$AUX_INCLUDE_DIR $CPPFLAGS"
     LDFLAGS="-L$AUX_LIBRARY_DIR $LDFLAGS"

    #########################################################################################

    for TOOL in CC CPP AR RANLIB CFLAGS CPPFLAGS LDFLAGS
    do
        export "${TOOL}"
    done

    #########################################################################################

    unset PKG_CONFIG_LIBDIR
    unset PKG_CONFIG_PATH
    unset PKG_CONFIG
    unset ACLOCAL_PATH

    unset LIBS

    # autoreconf --help

    unset AUTOCONF
    unset AUTOHEADER
    unset AUTOM4TE
    unset AUTOMAKE
    unset AUTOPOINT
    unset ACLOCAL
    unset GTKDOCIZE
    unset INTLTOOLIZE
    unset LIBTOOLIZE
    unset M4
    unset MAKE

    # https://stackoverflow.com/questions/18476490/what-is-purpose-of-target-arch-variable-in-makefiles
    unset TARGET_ARCH

    # https://keith.github.io/xcode-man-pages/xcrun.1.html
    unset SDKROOT

    unset PERL5LIB
}

############################################################################

case $1 in
    ''|--help|-h)
        help
        ;;
    version)
        shift

        [ -z "$1" ] && abort 1 "$ARG0 version <PYTHON-EDITION>, <PYTHON-EDITION> is unspecified. It can be 3.15 3.14, 3.13, 3.12, 3.11, 3.10, 3.9"

        PYTHON_EDITION="$1"

        package_info_unset
        package_info_python3

        PACKAGE_SRC_FILENAME="${PACKAGE_SRC_URL##*/}"
        PACKAGE_SRC_FILENAME_PREFIX="${PACKAGE_SRC_FILENAME%.tgz}"
        PACKAGE_VERSION="${PACKAGE_SRC_FILENAME_PREFIX##*-}"

        printf '%s\n' "$PACKAGE_VERSION"
        ;;
    config)
        shift

        [ -z "$1" ] && abort 1 '$ARG0 config <PYTHON-EDITION>, <PYTHON-EDITION> is unspecified. It can be 3.15 3.14, 3.13, 3.12, 3.11, 3.10, 3.9'

        PYTHON_EDITION="$1"

        show_config python3
        ;;
    install)
        shift

        inspect_install_arguments "$@"

        install_the_given_package tree
        install_the_given_package python3

        if [ "$KEEP_SESSION_DIR" != 1 ] ; then
            rm -rf "$SESSION_DIR"
        fi
        ;;
    *)  abort 1 "unrecognized argument: $1"
esac
