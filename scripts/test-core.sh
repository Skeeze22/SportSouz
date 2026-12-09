#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
task_cache="${TMPDIR:-/tmp}/ZdravSouz-core"
mkdir -p "$task_cache"
export CLANG_MODULE_CACHE_PATH="$task_cache/modules"
export SWIFTPM_MODULECACHE_OVERRIDE="$task_cache/modules"
swift test --scratch-path "$task_cache/build" --cache-path "$task_cache/cache" --manifest-cache local --disable-sandbox
