#!/bin/zsh
set -euo pipefail
repo_root="${0:A:h:h}"
sources=("$repo_root"/FreeFlow/**/*.swift)
sources=(${sources:#*/FreeFlowApp.swift})
xcrun swiftc -swift-version 6 -parse-as-library "${sources[@]}" "$repo_root/scripts/render-ui.swift" -o /tmp/freeflow-ui-render
/tmp/freeflow-ui-render
