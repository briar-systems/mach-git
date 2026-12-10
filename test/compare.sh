#!/bin/sh
# lists a directory as tree materialisation should leave it: each path with its
# type, a symlink's target, whether a file is executable, and a checksum of its
# content. `.git` is left out.
set -eu
cd "$1"
find . -path ./.git -prune -o -print | LC_ALL=C sort | while IFS= read -r p; do
    if [ -L "$p" ]; then
        echo "L $p $(readlink "$p")"
    elif [ -d "$p" ]; then
        echo "D $p"
    else
        x=-
        [ -x "$p" ] && x=x
        echo "F $p $x $(cksum < "$p")"
    fi
done
