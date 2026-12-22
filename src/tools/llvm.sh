#!/bin/sh
# llvm.sh -- build a pinned llvm from its release tarball, configured the same on every host, so a
# lane that judges by it judges by one compiler's code; a distro's build of the same version differs.
# hours of build, run by hand. profiles:
#   hearts  clang+lld 22.1.8 for test_hearts' reference, arm only (~/.cache/hearts/llvm-22.1.8)
#   abi     clang 23.1.6, the ABI judge of the abi lanes, every target they run (~/.cache/abi/llvm-23.1.6)
# usage: llvm.sh PROFILE [PREFIX]
set -eu
case ${1-} in
  hearts) V=22.1.8 SHA=922f1817a0df7b1489272d18134ee0087a8b068828f87ac63b9861b1a9965888
    C=${HEARTS_CACHE:-$HOME/.cache/hearts} W=${HEARTS_LLVM_WORK:-/var/tmp/hearts/llvm-$V} J=${HEARTS_LLVM_JOBS:-8}
    # kbuild asks clang some questions with no --target, so it defaults to arm64 on every host
    proj='clang;lld' tg='AArch64;ARM' dt=aarch64-unknown-linux-gnu ;;
  abi) V=23.1.6 SHA=d3b86ab29cfb4445a6652e5c2642ccc75e04e38084dde3701d323320f35a31da
    C=${ABI_CACHE:-$HOME/.cache/abi} W=${LLVM_WORK:-/var/tmp/abi/llvm-$V} J=${LLVM_JOBS:-4}
    # the peers link by each target's gcc, so clang alone; every call names its --target
    proj=clang tg='X86;AArch64;ARM;Mips;RISCV;WebAssembly' dt=x86_64-pc-linux-gnu ;;
  *) echo "usage: llvm.sh hearts|abi [PREFIX]" >&2; exit 1 ;;
esac
P=${2:-$C/llvm-$V}
for t in curl cmake ninja cc c++; do command -v $t >/dev/null || { echo "llvm.sh: no $t" >&2; exit 1; }; done
tgz=$C/src/llvm-project-$V.src.tar.xz
mkdir -p "$C/src" "$W/tmp"
[ -f "$tgz" ] || curl -sSfL -o "$tgz" "https://github.com/llvm/llvm-project/releases/download/llvmorg-$V/llvm-project-$V.src.tar.xz"
[ "$(sha256sum < "$tgz" | cut -d' ' -f1)" = "$SHA" ] || { echo "llvm.sh: $tgz is not the pinned llvm $V" >&2; exit 1; }
rm -rf "$W/llvm-project-$V.src" "$W/build"
(cd "$W" && tar xf "$tgz")
# no vc revision: it would carry a git suffix into the version text, so into hearts' .config
export TMPDIR=$W/tmp
cmake -S "$W/llvm-project-$V.src/llvm" -B "$W/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DLLVM_ENABLE_PROJECTS="$proj" -DLLVM_TARGETS_TO_BUILD="$tg" \
  -DLLVM_DEFAULT_TARGET_TRIPLE=$dt -DLLVM_APPEND_VC_REV=OFF -DLLVM_PARALLEL_LINK_JOBS=1 \
  -DLLVM_ENABLE_ASSERTIONS=OFF -DLLVM_INSTALL_TOOLCHAIN_ONLY=ON \
  -DCMAKE_INSTALL_PREFIX="$P"
ninja -C "$W/build" -j"$J" install
rm -rf "$W"
"$P/bin/clang" --version | head -1
