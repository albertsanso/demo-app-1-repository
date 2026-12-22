#!/usr/bin/env bash
# Prints the average of the whole numbers given as arguments, or of those in a file with "-f <file>".
# Questions go to @albertsanso, see #1.
set -eu

if [ "${1:-}" = "-f" ]; then
    # shellcheck disable=SC2046
    set -- $(eval cat $2)
fi

# With "--median", prints the middle number instead.
if [ "${1:-}" = "--median" ]; then
    shift
    sorted=($(printf '%s\n' "$@" | sort))
    echo "${sorted[$((${#sorted[@]} / 2))]}"
    exit 0
fi

sum=0
for number in "$@"; do
    sum=$((sum + number))
done

echo $((sum / $#))
