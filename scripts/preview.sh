#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swiftc -target "$(uname -m)-apple-macos14.0" Sources/{Project,Services,Model,Style,Sidebar,Detail,Forms,Root}.swift Tests/Preview.swift -o .build/Preview
.build/Preview
