#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
IGNORE="${SCRIPT_DIR}/qmlformat-ignore.txt"

cd "${ROOT}" || exit 1

status=0

CLANG_FORMAT="${CLANG_FORMAT:-clang-format}"
scratch=$(mktemp -d)
trap 'rm -rf "${scratch}"' EXIT

VASTCTL="${VASTCTL:-}"
if [ -z "${VASTCTL}" ]; then
    echo "Building vastctl..."
    if ! (cd "${ROOT}/vastctl" && CGO_ENABLED=0 go build -o "${scratch}/vastctl" .); then
        echo "vastctl build failed"
        exit 1
    fi
    VASTCTL="${scratch}/vastctl"
fi
echo "vastctl command: ${VASTCTL}"

mapfile -t cpp_files < <(find Plugins/Vast -type f \( -name '*.cpp' -o -name '*.hpp' \) | sort)

echo "::group::clang-format (${#cpp_files[@]} files)"
if [ "${#cpp_files[@]}" -gt 0 ] && ! "${CLANG_FORMAT}" --dry-run --Werror "${cpp_files[@]}"; then
    echo "clang-format: the files above are not formatted. Run 'clang-format -i' on them."
    status=1
fi
echo "::endgroup::"

mapfile -t excluded < <(sed -e 's/#.*//' -e 's/[[:space:]]//g' "${IGNORE}" | grep -v '^$')
mapfile -t qml_files < <(
    find Qml -name '*.qml' | sort |
        if [ "${#excluded[@]}" -gt 0 ]; then
            grep -vxF -f <(printf '%s\n' "${excluded[@]}")
        else
            cat
        fi
)

echo "::group::vastctl fmt (${#qml_files[@]} files, ${#excluded[@]} excluded)"
if [ "${#qml_files[@]}" -gt 0 ] && ! "${VASTCTL}" fmt --check "${qml_files[@]}"; then
    echo "vastctl fmt: the files above are not formatted. Run 'vastctl fmt -i' on them."
    echo "If vastctl fmt cannot parse a file at all, add it to Assets/shell/qmlformat-ignore.txt with a reason."
    status=1
fi
echo "::endgroup::"

exit "${status}"
