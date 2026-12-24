#!/bin/zsh
set -euo pipefail
repo_root="${0:A:h:h}"
sources=("$repo_root"/Submix/**/*.swift)
sources=(${sources:#*/SubmixApp.swift})
xcrun swiftc -swift-version 6 -parse-as-library "${sources[@]}" "$repo_root/scripts/render-ui.swift" -o /tmp/submix-ui-render
/tmp/submix-ui-render
