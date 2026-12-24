#!/bin/bash
set -eu
cd "$(dirname "$0")"
exec bash ../Tools/build.sh TokenBar
