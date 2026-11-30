#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

godot_bin=${GODOT_BIN:-godot}
godot_version='4.5.1.stable.official.f62fdbde1'
installed_version=$("$godot_bin" --version | tr -d '\r')
if [[ "$installed_version" != "$godot_version" ]]; then
    printf 'Expected Godot %s, found %s\n' "$godot_version" "$installed_version" >&2
    exit 1
fi

mkdir -p build/ci
run_godot() {
    local stderr_log="build/ci/$1.stderr.log"
    shift
    local status=0
    "$godot_bin" --headless --path . "$@" 2>"$stderr_log" || status=$?
    cat "$stderr_log" >&2
    if grep -Eq 'SCRIPT ERROR|(^|[[:space:]])ERROR:' "$stderr_log"; then
        return 1
    fi
    return "$status"
}

case "${1:-all}" in
    all|test|smoke) ;;
    *)
        printf 'Usage: %s [test|smoke]\n' "$0" >&2
        exit 2
        ;;
esac

run_godot import --import

if [[ "${1:-all}" != smoke ]]; then
    rm -f build/ci/gut.xml
    run_godot gut -s addons/gut/gut_cmdln.gd -gdir=res://tests/gut \
        -ginclude_subdirs -gjunit_xml_file=res://build/ci/gut.xml -gexit
    "${PYTHON_BIN:-python3}" - build/ci/gut.xml <<'PY'
import sys
import xml.etree.ElementTree as ET

try:
    report = ET.parse(sys.argv[1]).getroot()
except (OSError, ET.ParseError) as error:
    raise SystemExit(f"Unable to read the GUT JUnit report: {error}") from error

cases = report.findall(".//testcase")
executed = [case for case in cases if case.find("skipped") is None]
if not executed:
    raise SystemExit("GUT JUnit report contains zero executed tests.")
if any(case.find("failure") is not None or case.find("error") is not None for case in executed):
    raise SystemExit("GUT JUnit report contains failed tests.")
print(f"GUT JUnit report confirms {len(executed)} executed test(s).")
PY
fi

if [[ "${1:-all}" != test ]]; then
    run_godot smoke --quit-after 5
fi
