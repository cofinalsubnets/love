#!/bin/sh
# hearts-llvm.sh -- the clang+lld test_hearts' reference borrows: llvm.sh's hearts profile
# usage: hearts-llvm.sh [PREFIX]   (default ~/.cache/hearts/llvm-22.1.8)
exec sh "$(dirname "$0")/llvm.sh" hearts "$@"
