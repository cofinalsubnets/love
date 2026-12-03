#!/bin/sh
# nest.sh -- the nest, as post.l's (nest _) reads it: $LOVE_NEST, else $XDG_DATA_HOME/love,
# else $HOME/.love (/.love with no HOME); set and empty is no nest, /dev/null. for shell under
# a make that no love runs above
if [ -n "${LOVE_NEST:-}" ]; then echo "$LOVE_NEST"
elif [ "${LOVE_NEST+set}" = set ]; then echo /dev/null
elif [ -n "${XDG_DATA_HOME:-}" ]; then echo "$XDG_DATA_HOME/love"
else echo "${HOME:-}/.love"; fi
