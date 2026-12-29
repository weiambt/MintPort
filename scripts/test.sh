#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -target "$(uname -m)-apple-macos14.0" -warnings-as-errors Sources/{Project,Services}.swift Tests/Lifecycle.swift -o .build/Lifecycle
.build/Lifecycle
swiftc -target "$(uname -m)-apple-macos14.0" -warnings-as-errors Sources/{Project,Services,Model}.swift Tests/ModelTest.swift -o .build/ModelTest
.build/ModelTest
scripts/test-cli.sh
