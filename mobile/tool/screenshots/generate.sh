#!/usr/bin/env bash
# Generates the Google Play artwork. Extra arguments go to flutter test, for example --name phone.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
dart run slang
flutter test --reporter=compact tool/screenshots/store_assets_test.dart "$@"
echo "Images écrites dans $(pwd)/tool/screenshots/outputs/store"
