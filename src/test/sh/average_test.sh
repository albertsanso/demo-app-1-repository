#!/usr/bin/env bash
# Tests for scripts/average.sh. Run from the repository root: bash src/test/sh/average_test.sh
# Exits non-zero if a test fails.
set -u

script="scripts/average.sh"
script_path="$PWD/$script"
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

# expect_name_not_run <name> <file name> <exists>: runs the script with -f <file name> from $tmp_dir, where a
# command in the file name such as "touch marker" would create $tmp_dir/marker. If <exists> is "yes", the file is
# created with "2 4" and the script must print 3, exit 0 and write nothing on stderr; otherwise there is no such
# file and the script must fail as for any missing file. In both cases no marker may be left behind.
expect_name_not_run() {
    local name="$1" file_name="$2" exists="$3"
    rm -f "$tmp_dir/marker"
    if [ "$exists" = "yes" ]; then
        printf '2 4\n' >"$tmp_dir/$file_name"
    fi
    tests=$((tests + 1))
    local output status
    output="$(cd "$tmp_dir" && bash "$script_path" -f "$file_name" 2>"$tmp_dir/stderr")"
    status=$?
    if [ "$exists" = "yes" ]; then
        if [ "$status" -ne 0 ]; then
            fail "$name: exit status $status, expected 0 (stderr: $(cat "$tmp_dir/stderr"))"
        elif [ "$output" != "3" ]; then
            fail "$name: printed '$output', expected '3'"
        elif [ -s "$tmp_dir/stderr" ]; then
            fail "$name: unexpected error output: $(cat "$tmp_dir/stderr")"
        fi
        rm -f -- "$tmp_dir/$file_name"
    else
        if [ "$status" -eq 0 ]; then
            fail "$name: exit status 0, expected a failure (stdout: '$output')"
        elif [ -n "$output" ]; then
            fail "$name: printed '$output' on stdout, expected nothing"
        elif [ ! -s "$tmp_dir/stderr" ]; then
            fail "$name: no error message on stderr"
        fi
    fi
    tests=$((tests + 1))
    if [ -e "$tmp_dir/marker" ]; then
        fail "$name: a command in the file name was run (marker file created)"
    fi
    rm -f "$tmp_dir/marker"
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

printf '3 5\n' >"$tmp_dir/my numbers.txt"
expect_output "file whose name holds spaces" "4" -f "$tmp_dir/my numbers.txt"

# A file name with shell syntax is only a name: nothing in it is run.
# shellcheck disable=SC2016
{
    expect_name_not_run "file name with ;" 'n;touch marker' yes
    expect_name_not_run "file name with \$(...)" 'n$(touch marker)' yes
    expect_name_not_run "file name with backticks" 'n`touch marker`' yes
    expect_name_not_run "missing file name with ;" 'n;touch marker' no
    expect_name_not_run "missing file name with \$(...)" 'n$(touch marker)' no
    expect_name_not_run "missing file name with backticks" 'n`touch marker`' no
    expect_name_not_run "file name with && and a quote" "n' && touch marker && '" yes
    expect_name_not_run "file name with a pipe" 'n|touch marker' yes
    expect_name_not_run "file name with a newline" $'n\ntouch marker' yes
    expect_name_not_run "file name with \${...} expansion" 'n${x:=$(touch marker)}' yes
}

# A file name is one name: no globbing, no splitting, and a leading "-" is not an option.
printf '3 5\n' >"$tmp_dir/two  spaces and	tab.txt"
expect_output "file whose name holds repeated spaces and a tab" "4" -f "$tmp_dir/two  spaces and	tab.txt"

printf '3 5\n' >"$tmp_dir/ leading and trailing space "
expect_output "file whose name starts and ends with a space" "4" -f "$tmp_dir/ leading and trailing space "

mkdir "$tmp_dir/glob"
printf '10\n' >"$tmp_dir/glob/a1"
printf '20\n' >"$tmp_dir/glob/a2"
expect_failure "file name with * is not expanded to other files" -f "$tmp_dir/glob/a*"
printf '6 8\n' >"$tmp_dir/glob/a*"
expect_output "file named with * is read itself" "7" -f "$tmp_dir/glob/a*"

tests=$((tests + 1))
if [ "$(cd "$tmp_dir" && bash "$script_path" -f "my numbers.txt" 2>&1)" != "4" ]; then
    fail "relative file name with spaces read from its directory: expected '4'"
fi

tests=$((tests + 1))
if [ "$(cd "$tmp_dir" && printf '1 3\n' >-n && bash "$script_path" -f -n 2>&1)" != "2" ]; then
    fail "file named -n is read as a file, not taken as an option"
fi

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
