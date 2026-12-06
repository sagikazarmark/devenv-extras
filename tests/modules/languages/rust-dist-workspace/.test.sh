#!/usr/bin/env bash
set -euo pipefail

dist --version | grep -q "0.32.0"

echo "rust-dist-workspace fixture passed"
