#!/usr/bin/env bash
# Tests for scripts/average.sh. Run from the repository root: bash src/test/sh/average_test.sh
# Exits non-zero if a test fails.
set -u

script="scripts/average.sh"
failures=0
tests=0

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

fail() {
    echo "FAIL: $1" >&2
    failures=$((failures + 1))
}

# expect_output <name> <expected stdout> <args...>: the script succeeds and prints exactly the expected text.
expect_output() {
    local name="$1" expected="$2"
    shift 2
    tests=$((tests + 1))
    local output status
    output="$(bash "$script" "$@" 2>"$tmp_dir/stderr")"
    status=$?
    if [ "$status" -ne 0 ]; then
        fail "$name: exit status $status, expected 0 (stderr: $(cat "$tmp_dir/stderr"))"
    elif [ "$output" != "$expected" ]; then
        fail "$name: printed '$output', expected '$expected'"
    elif [ -s "$tmp_dir/stderr" ]; then
        fail "$name: unexpected error output: $(cat "$tmp_dir/stderr")"
    fi
}

# expect_failure <name> <args...>: the script exits non-zero, prints nothing on stdout and an error on stderr.
expect_failure() {
    local name="$1"
    shift
    tests=$((tests + 1))
    local output status
    output="$(bash "$script" "$@" 2>"$tmp_dir/stderr")"
    status=$?
    if [ "$status" -eq 0 ]; then
        fail "$name: exit status 0, expected a failure (stdout: '$output')"
    elif [ -n "$output" ]; then
        fail "$name: printed '$output' on stdout, expected nothing"
    elif [ ! -s "$tmp_dir/stderr" ]; then
        fail "$name: no error message on stderr"
    fi
}

# Averages of arguments
expect_output "single number" "7" 7
expect_output "exact average" "2" 1 2 3
expect_output "two equal numbers" "5" 5 5
expect_output "result is truncated to a whole number" "1" 1 2
expect_output "truncation of a larger fraction" "2" 1 2 2 4
expect_output "zeros" "0" 0 0 0
expect_output "negative numbers" "-3" -2 -4
expect_output "mixed signs cancel out" "0" -5 5
expect_output "large numbers" "1500000000" 1000000000 2000000000
expect_output "many arguments" "50" $(seq 0 100)

# Averages of numbers in a file
printf '2 4\n6\n' >"$tmp_dir/numbers.txt"
expect_output "numbers from a file on several lines" "4" -f "$tmp_dir/numbers.txt"

printf '10\n' >"$tmp_dir/one.txt"
expect_output "single number from a file" "10" -f "$tmp_dir/one.txt"

printf '1\t2\n\n3   4\n' >"$tmp_dir/spaced.txt"
expect_output "file with tabs, blank lines and repeated spaces" "2" -f "$tmp_dir/spaced.txt"

printf -- '-10 -20\n' >"$tmp_dir/negative.txt"
expect_output "negative numbers from a file" "-15" -f "$tmp_dir/negative.txt"

# A file is only read with -f as first argument; otherwise -f is not special.
expect_failure "-f not in first position is treated as a number" 1 -f "$tmp_dir/one.txt"

# Failures
expect_failure "no arguments"
expect_failure "word that is not a number" abc
expect_failure "word that is not a number among numbers" 1 two 3
expect_failure "-f without a file" -f
expect_failure "-f with a file that does not exist" -f "$tmp_dir/missing.txt"

: >"$tmp_dir/empty.txt"
expect_failure "-f with an empty file" -f "$tmp_dir/empty.txt"

printf '1 x 3\n' >"$tmp_dir/word.txt"
expect_failure "-f with a file that holds a word" -f "$tmp_dir/word.txt"

echo "$tests tests, $failures failed"
[ "$failures" -eq 0 ]
