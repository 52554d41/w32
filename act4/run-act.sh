#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
cd "${ROOT}"

exec python3 act4/run_act.py \
    --work act4/work/w32-rv32im \
    --vvp tb_act.vvp \
    --compile \
    "$@"
