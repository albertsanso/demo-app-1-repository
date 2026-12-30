#!/usr/bin/env bash
# Tests for the Tests section of README.md. Run from the repository root:
# bash src/test/sh/readme_tests_section_test.sh
# Exits non-zero if a test fails.
set -u

readme="README.md"
base_rev="${README_BASE_REV:-9f35f5eb2a716ac41f0f3e461b40c72b140eb265}"
failures=0
tests=0

check() {
    tests=$((tests + 1))
    local name="$1"
    shift
    if ! "$@"; then
        echo "FAIL: $name" >&2
        failures=$((failures + 1))
    fi
}

line_of() { grep -nxF -- "$1" "$readme" | cut -d: -f1; }

# Lines between '## Tests' and the next heading (exclusive), as they are.
tests_section_raw() {
    awk '/^## Tests$/ { on = 1; next } on && /^#{1,6} / { exit } on' "$readme"
}
# Body of the section with blank lines removed, joined with spaces.
tests_body() { tests_section_raw | grep -v '^[[:space:]]*$' | tr '\n' ' ' | sed 's/ $//'; }

# AC-1
heading_once() { [ "$(grep -cxF -- '## Tests' "$readme")" -eq 1 ]; }
heading_placed() {
    local h t m
    h="$(line_of '## How a change reaches main')"
    t="$(line_of '## Tests')"
    m="$(line_of '## Maintainer')"
    [ -n "$h" ] && [ -n "$t" ] && [ -n "$m" ] && [ "$t" -gt "$h" ] && [ "$m" -gt "$t" ] || return 1
    # No other heading between 'How a change reaches main' and Tests, or Tests and Maintainer.
    [ "$(sed -n "$((h + 1)),$((t - 1))p" "$readme" | grep -cE '^#{1,6} ')" -eq 0 ] &&
        [ "$(sed -n "$((t + 1)),$((m - 1))p" "$readme" | grep -cE '^#{1,6} ')" -eq 0 ]
}
blank_around_heading() {
    local t
    t="$(line_of '## Tests')"
    [ -z "$(sed -n "$((t - 1))p" "$readme")" ] && [ -n "$(sed -n "$((t - 2))p" "$readme")" ] &&
        [ -z "$(sed -n "$((t + 1))p" "$readme")" ] && [ -n "$(sed -n "$((t + 2))p" "$readme")" ]
}
blank_before_maintainer() {
    local m
    m="$(line_of '## Maintainer')"
    [ -z "$(sed -n "$((m - 1))p" "$readme")" ] && [ -n "$(sed -n "$((m - 2))p" "$readme")" ]
}

# AC-2
body_one_paragraph() {
    # Body: blank, then non-blank lines, then exactly one trailing blank line.
    local raw
    raw="$(tests_section_raw)"
    printf '%s\n' "$raw" | awk 'NR == 1 && $0 != "" { bad = 1 }
        NR > 1 && $0 == "" { blanks++ }
        NR > 1 && $0 != "" && blanks > 0 { bad = 1 }
        END { exit bad }'
}
body_one_sentence() {
    local body
    body="$(tests_body)"
    # Remove inline code, so that dots in paths do not count as sentence ends.
    local prose
    prose="$(printf '%s' "$body" | sed 's/`[^`]*`//g')"
    [ "$(printf '%s' "$prose" | tr -cd '.!?' | wc -c)" -eq 1 ] && printf '%s' "$body" | grep -qE '\.$'
}
body_names_folder() { tests_body | grep -qF '`src/test/sh/`'; }
body_says_bash() { tests_body | grep -qF '`bash`'; }
body_says_root() { tests_body | grep -qiF 'repository root'; }
body_has_example() { tests_body | grep -qF '`bash src/test/sh/average_test.sh`'; }
# The command is given as an example, not as the only test.
body_says_example() { tests_body | grep -qiE 'example[^`]*`bash src/test/sh/average_test\.sh`'; }

# AC-3: run the example command, as written in the README, from the repository root.
example_command() { tests_body | grep -oE '`bash src/test/sh/[^`]*`' | head -n 1 | tr -d '`'; }
example_runs() {
    local cmd out rc
    cmd="$(example_command)"
    [ "$cmd" = "bash src/test/sh/average_test.sh" ] || return 1
    out="$(cd "$(git rev-parse --show-toplevel)" && eval "$cmd" 2>/dev/null)"
    rc=$?
    [ "$rc" -eq 0 ] && printf '%s\n' "$out" | tail -n 1 | grep -qxE '[0-9]+ tests, 0 failed'
}

# AC-4: compared with the base, only the Tests heading, its text and blank lines are added.
only_additions() {
    git cat-file -e "$base_rev:$readme" 2>/dev/null || return 1
    [ "$(git diff --no-index --numstat <(git show "$base_rev:$readme") "$readme" | awk '{ print $2 }')" = "0" ]
}
rest_identical() {
    local t m
    t="$(line_of '## Tests')"
    m="$(line_of '## Maintainer')"
    # Drop the heading, its body and the blank line before Maintainer; keep the blank before the heading.
    diff <(git show "$base_rev:$readme") <(sed "${t},$((m - 1))d" "$readme") >/dev/null
}
license_last() { [ "$(grep -E '^#{1,6} ' "$readme" | tail -n 1)" = "## License" ]; }
license_sentence() {
    [ "$(sed -n '/^## License$/,$p' "$readme" | tail -n +2 | grep -v '^[[:space:]]*$')" = \
        "This repository is licensed under the MIT License." ]
}
ends_with_newline() { [ "$(tail -c 1 "$readme" | od -An -c | tr -d ' ')" = '\n' ]; }

# AC-5: both test scripts pass, and the license test still fails on other edits.
script_passes() { bash "$1" >/dev/null 2>&1; }

tmp=""
cleanup() { [ -n "$tmp" ] && rm -rf "$tmp"; }
trap cleanup EXIT
make_clone() {
    tmp="$(mktemp -d)"
    git clone -q "$(git rev-parse --show-toplevel)" "$tmp/repo" 2>/dev/null || return 1
    mkdir -p "$tmp/repo/src/test/sh"
    cp src/test/sh/readme_license_test.sh "$tmp/repo/src/test/sh/"
}
# Applies a sed edit to a copy of README.md and runs the license test on it.
license_test_with() {
    cp "$readme" "$tmp/repo/README.md"
    sed -i "$1" "$tmp/repo/README.md"
    (cd "$tmp/repo" && bash src/test/sh/readme_license_test.sh >/dev/null 2>&1)
}
fails_on_purpose_edit() { ! license_test_with 's/It is used to/It is meant to/'; }
fails_on_maintainer_edit() { ! license_test_with 's/the owner of the repository/the owner of this repository/'; }
fails_on_heading_rename() { ! license_test_with 's/^## Status$/## State/'; }
fails_on_license_edit() { ! license_test_with 's/MIT License\./Apache License./'; }
fails_on_license_moved() { ! license_test_with '$a\\n## Extra\n\nMore.'; }
fails_on_missing_newline() {
    cp "$readme" "$tmp/repo/README.md"
    printf '%s' "$(cat "$tmp/repo/README.md")" > "$tmp/repo/README.md"
    ! (cd "$tmp/repo" && bash src/test/sh/readme_license_test.sh >/dev/null 2>&1)
}
passes_unmodified_clone() { license_test_with 's/^//'; }

check "AC-1 '## Tests' appears exactly once as a line" heading_once
check "AC-1 '## Tests' is between 'How a change reaches main' and 'Maintainer'" heading_placed
check "AC-1 one blank line before and after '## Tests'" blank_around_heading
check "AC-1 one blank line separates the Tests text and '## Maintainer'" blank_before_maintainer
check "AC-2 Tests section holds one paragraph and nothing else" body_one_paragraph
check "AC-2 Tests section is one sentence ending with a full stop" body_one_sentence
check "AC-2 sentence names src/test/sh/ as inline code" body_names_folder
check "AC-2 sentence says scripts are run with bash" body_says_bash
check "AC-2 sentence says to run from the repository root" body_says_root
check "AC-2 sentence gives the example command as inline code" body_has_example
check "AC-2 sentence presents the command as an example" body_says_example
check "AC-3 example command exits 0 with 'N tests, 0 failed'" example_runs
check "AC-4 README diff against $base_rev only adds lines" only_additions
check "AC-4 README without the Tests section equals $base_rev" rest_identical
check "AC-4 '## License' is the last section" license_last
check "AC-4 License sentence unchanged" license_sentence
check "AC-4 README ends with a newline" ends_with_newline
check "AC-5 average_test.sh passes" script_passes src/test/sh/average_test.sh
check "AC-5 readme_license_test.sh passes" script_passes src/test/sh/readme_license_test.sh
if make_clone; then
    check "AC-5 license test passes on an unmodified copy" passes_unmodified_clone
    check "AC-5 license test fails on a Purpose edit" fails_on_purpose_edit
    check "AC-5 license test fails on a Maintainer edit" fails_on_maintainer_edit
    check "AC-5 license test fails on a renamed heading" fails_on_heading_rename
    check "AC-5 license test fails on a changed License sentence" fails_on_license_edit
    check "AC-5 license test fails when License is not last" fails_on_license_moved
    check "AC-5 license test fails without a final newline" fails_on_missing_newline
else
    check "AC-5 temporary clone for mutation checks" false
fi

echo "$tests tests, $failures failed"
[ "$failures" -eq 0 ]
