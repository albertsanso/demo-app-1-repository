#!/usr/bin/env bash
# Prints the average of the whole numbers given as arguments.
# Questions go to @albertsanso, see #1.
set -eu

sum=0
for number in "$@"; do
    sum=$((sum + number))
done

echo $((sum / ($# - 1)))
