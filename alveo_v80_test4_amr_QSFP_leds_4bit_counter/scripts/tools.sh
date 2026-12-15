#!/usr/bin/env bash
# Run AMD tools with a project-local home and scratch area, and no writable
# access to the host filesystem outside this tree.
set -eo pipefail
root=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$root"
mkdir -p build/{home,tmp,hw}
tools=${AMD_ROOT:-$HOME/xilinx/2026.1}
licenses=${XILINXD_LICENSE_FILE:-$HOME/.Xilinx/V80_AMR_2026_1_Alveo_Only.lic:$HOME/.Xilinx/V80_SMBus.lic}
exec bwrap --ro-bind / / --dev /dev --proc /proc --bind "$root" "$root" \
    --bind "$root/build/tmp" /tmp --chdir "$root" \
    /usr/bin/env -i HOME="$root/build/home" USER="$USER" LOGNAME="$USER" \
    PATH=/usr/bin:/bin TMPDIR=/tmp LANG=C.UTF-8 AMD_ROOT="$tools" \
    XILINXD_LICENSE_FILE="$licenses" PYTHONDONTWRITEBYTECODE=1 \
    bash -ec '
        source "$AMD_ROOT/Vitis/settings64.sh"
        export PATH="$AMD_ROOT/tps/lnx64/cmake-4.0.1/bin:$PATH"
        exec "$@"
    ' bash "$@"
