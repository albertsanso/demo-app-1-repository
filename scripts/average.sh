#!/usr/bin/env bash
# Prints the average of the whole numbers given as arguments, or of those in a file with "-f <file>".
# Questions go to @albertsanso, see #1.
set -eu

if [ "${1:-}" = "-f" ]; then
    # shellcheck disable=SC2046
    set -- $(eval cat $2)
fi

sum=0
for number in "$@"; do
    sum=$((sum + number))
done

echo $((sum / $#))
