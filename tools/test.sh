#!/usr/bin/env bash
# Runs the Flutter tests in the time zone the expected values were made in (see test/core_test.dart).
set -euo pipefail
cd "$(dirname "$0")/.."
TZ=Europe/Paris flutter test "$@"
