#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/cache
xcrun swiftc -parse-as-library -module-cache-path build/cache Tests/QuickLookCheck.swift -o build/quicklook-check
pluginkit -m -v -i uk.nickhodges.CueLook.Preview
start=$(date '+%Y-%m-%d %H:%M:%S')
build/quicklook-check
events=$(/usr/bin/log show --start "$start" --style compact --info --predicate \
  'process == "CueLookPreview" AND subsystem == "uk.nickhodges.CueLook.Preview" AND category == "Rendering"')
echo "$events"
for result in 'CUE sheet track list' 'm-TAGS track list' 'Markdown preview'; do
  if ! grep -Fq "Prepared $result" <<< "$events"; then
    echo "Could not confirm $result in the system log." >&2
    exit 1
  fi
done
