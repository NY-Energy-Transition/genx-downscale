#!/usr/bin/env bash
# Record the Python package's outputs from the parity fixture into test/parity/python/.
#
# Usage: test/parity/record_python.sh <python checkout> <scratch>
#   <python checkout>  a checkout of this repository at commit 92ee7df, or a later commit whose src/genx_tools/ is
#                      unchanged (the package was genx_downscale before 92ee7df); the script runs it with uv run
#   <scratch>          a directory outside this repository for the fixture and the outputs; emptied first
# JULIA sets the Julia command (default julia), e.g. JULIA="julia +1.12" with juliaup.
set -euo pipefail
[ $# -eq 2 ] || { sed -n 4,8p "$0"; exit 2; }
PY=$(cd "$1" && pwd); SCRATCH=$2
HERE=$(cd "$(dirname "$0")" && pwd); REPO=$(cd "$HERE/../.." && pwd)
jl() { ${JULIA:-julia} --startup-file=no --project="$REPO" "$@"; }
rm -rf "$SCRATCH"; mkdir -p "$SCRATCH/outputs" "$SCRATCH/logs"
jl -e 'include(ARGS[1]); Fixture.write_fixture(ARGS[2], ARGS[3])' "$HERE/fixture.jl" "$SCRATCH/inputs" "$REPO/test/data"
grep -v '^#' "$HERE/cases.txt" | while read -r case command args; do
    [ -n "$case" ] || continue
    mkdir -p "$SCRATCH/outputs/$case"
    args=${args//\{in\}/$SCRATCH/inputs}; args=${args//\{out\}/$SCRATCH/outputs/$case}; args=${args//\{parity\}/$HERE}
    # shellcheck disable=SC2086
    uv run -q --project "$PY" python -m "genx_tools.$command" $args > "$SCRATCH/logs/$case.$command.log"
done
rm -rf "$HERE/python"; mkdir -p "$HERE/python"
jl -e 'include(ARGS[1]); write(ARGS[2], join(Parity.manifest(ARGS[3], ARGS[4]), "\n") * "\n")' \
    "$HERE/parity.jl" "$HERE/python/manifest.txt" "$SCRATCH/outputs" "$SCRATCH/inputs"
# the files the commands write that are under 64 kB, in full, to show what differs when a test fails (config/grid,
# config/load and simulation.json are the fixture's, copied by build)
(cd "$SCRATCH/outputs" && find . -type f -size -64k ! -path '*/config/grid/*' ! -path '*/config/load/*' \
    ! -name simulation.json | sed 's|^\./||' | sort) | while read -r f; do
    mkdir -p "$HERE/python/$(dirname "$f")"; cp "$SCRATCH/outputs/$f" "$HERE/python/$f"
done
echo "recorded $(wc -l < "$HERE/python/manifest.txt") outputs in $HERE/python"
