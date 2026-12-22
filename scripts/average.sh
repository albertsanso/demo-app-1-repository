#!/usr/bin/env bash
# Prints the average of the whole numbers given as arguments, or of those in a file with "-f <file>".
# With "--median" as the first argument, prints their median.
# Questions go to @albertsanso, see #1.
set -eu

if [ "${1:-}" = "-f" ]; then
    # shellcheck disable=SC2046
    set -- $(eval cat $2)
fi

# With "--median", prints the middle number instead; for an even count, the integer mean of the two middle ones.
if [ "${1:-}" = "--median" ]; then
    shift
    [ "$#" -gt 0 ] || { echo "usage: average.sh --median <number>..." >&2; exit 2; }
    for number in "$@"; do
        [[ "$number" =~ ^-?[0-9]+$ ]] || { echo "not a whole number: $number" >&2; exit 2; }
    done
    mapfile -t sorted < <(printf '%s\n' "$@" | sort -n)
    count=${#sorted[@]}
    echo $(((sorted[(count - 1) / 2] + sorted[count / 2]) / 2))
    exit 0
fi

sum=0
for number in "$@"; do
    sum=$((sum + number))
done

echo $((sum / $#))
