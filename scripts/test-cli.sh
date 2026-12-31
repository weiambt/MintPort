#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
target="$(uname -m)-apple-macos14.0"
swiftc -target "$target" -warnings-as-errors -D MINTPORT_TEST Sources/Project.swift CLI/main.swift -o .build/mintport-test
swiftc -target "$target" -warnings-as-errors Sources/{Project,Services,Model}.swift Tests/Registration.swift -o .build/Registration
.build/Registration
swiftc -target "$target" -warnings-as-errors Sources/{Project,Services,Model}.swift Tests/Commands.swift -o .build/Commands
.build/Commands
swiftc -target "$target" -warnings-as-errors Sources/{Project,Services,Model}.swift Tests/Ordering.swift -o .build/Ordering
.build/Ordering
