#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/quotes
stage=$(mktemp -d .build/quotes/build.XXXXXX)
trap 'rm -f "$stage/jdgold"; rmdir "$stage"' EXIT
swiftc -parse-as-library -O Sources/Prices.swift CLI/Quotes.swift -o "$stage/jdgold"
"$stage/jdgold" --describe >/dev/null
mv "$stage/jdgold" .build/quotes/jdgold
