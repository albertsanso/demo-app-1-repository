#!/usr/bin/env bash
# Tests for the License section of README.md. Run from the repository root:
# bash src/test/sh/readme_license_test.sh
# Exits non-zero if a test fails.
set -u

readme="README.md"
failures=0
tests=0

fail() {
    echo "FAIL: $1" >&2
    failures=$((failures + 1))
}

check() {
    tests=$((tests + 1))
    local name="$1"
    shift
    if ! "$@"; then
        fail "$name"
    fi
}

# AC-1: exactly one line '## License', it comes after '## Maintainer' and is the last section.
license_heading_once() { [ "$(grep -cxF -- '## License' "$readme")" -eq 1 ]; }
license_after_maintainer() {
    local m l
    m="$(grep -nxF -- '## Maintainer' "$readme" | cut -d: -f1)"
    l="$(grep -nxF -- '## License' "$readme" | cut -d: -f1)"
    [ -n "$m" ] && [ -n "$l" ] && [ "$l" -gt "$m" ]
}
license_is_last_section() {
    [ "$(grep -E '^#{1,6} ' "$readme" | tail -n 1)" = "## License" ]
}
ci_heading_check_passes() {
    # Same check as .github/workflows/ci.yml when README_REQUIRED_HEADING is '## License'.
    REQUIRED_HEADING='## License'
    ! { [ -n "$REQUIRED_HEADING" ] && ! grep -qxF -- "$REQUIRED_HEADING" "$readme"; }
}

# Text of the License section: everything after the heading, blank lines removed.
section_body() { sed -n '/^## License$/,$p' "$readme" | tail -n +2 | grep -v '^[[:space:]]*$'; }

# AC-2: exactly one sentence, naming the "MIT License".
body_is_one_line() { [ "$(section_body | wc -l)" -eq 1 ]; }
body_names_mit_license() { section_body | grep -qF 'MIT License'; }
body_says_licensed() { section_body | grep -qiE 'licensed under the MIT License'; }
body_is_one_sentence() {
    local body
    body="$(section_body)"
    # Exactly one sentence terminator, at the end.
    [ "$(printf '%s' "$body" | tr -cd '.!?' | wc -c)" -eq 1 ] && printf '%s' "$body" | grep -qE '[.!?]$'
}
body_is_expected_sentence() { [ "$(section_body)" = "This repository is licensed under the MIT License." ]; }

# AC-3: nothing above the License section changes compared with the base commit,
# apart from the '## Tests' section that was added after it.
base_rev="${BASE_REV:-2dd3df9c69892789266b6ff42a7143101b223d37}"
# Drops the '## Tests' section: its heading and every line up to the next heading.
without_tests_section() {
    awk '/^## Tests$/ { skip = 1; next } skip && /^#+ / { skip = 0 } !skip'
}
prefix_unchanged() {
    local l
    l="$(grep -nxF -- '## License' "$readme" | cut -d: -f1)"
    [ -n "$l" ] || return 1
    git cat-file -e "$base_rev:$readme" 2>/dev/null || { echo "SKIP-AS-FAIL: base $base_rev not available" >&2; return 1; }
    # The new section is preceded by one blank separator line.
    diff <(git show "$base_rev:$readme") <(head -n $((l - 2)) "$readme" | without_tests_section) >/dev/null
}
separator_is_blank() {
    local l
    l="$(grep -nxF -- '## License' "$readme" | cut -d: -f1)"
    [ -z "$(sed -n "$((l - 1))p" "$readme")" ]
}

# AC-4: no link in the section, and no reference to a LICENSE file.
body_has_no_link() { ! section_body | grep -qE '\]\(|<https?:|https?://|\[[^]]*\]'; }
body_names_no_license_file() { ! section_body | grep -qE 'LICENSE|COPYING'; }

ends_with_newline() { [ "$(tail -c 1 "$readme" | od -An -c | tr -d ' ')" = '\n' ]; }

check "AC-1 '## License' appears exactly once as a line" license_heading_once
check "AC-1 '## License' comes after '## Maintainer'" license_after_maintainer
check "AC-1 '## License' is the last section" license_is_last_section
check "AC-1 CI required-heading check passes for '## License'" ci_heading_check_passes
check "AC-2 License section has one non-blank line" body_is_one_line
check "AC-2 License section is one sentence" body_is_one_sentence
check "AC-2 sentence names the 'MIT License'" body_names_mit_license
check "AC-2 sentence says licensed under the MIT License" body_says_licensed
check "AC-2 sentence matches the example" body_is_expected_sentence
check "AC-3 text above the License section is unchanged" prefix_unchanged
check "AC-3 one blank line separates Maintainer and License" separator_is_blank
check "AC-4 sentence contains no link" body_has_no_link
check "AC-4 sentence references no LICENSE file" body_names_no_license_file
check "README ends with a newline" ends_with_newline

echo "$tests tests, $failures failed"
[ "$failures" -eq 0 ]
