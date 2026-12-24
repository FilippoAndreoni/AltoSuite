#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc Shared/MenuFace.swift Tools/ContactSheet/main.swift -o .build/ContactSheet
.build/ContactSheet "${1:-.build/sheet}" ".build/${BUILD_FOLDER:-apps}"
