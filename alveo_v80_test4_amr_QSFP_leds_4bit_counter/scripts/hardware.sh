#!/usr/bin/env bash
set -euo pipefail
sha256sum -c vendor/SHA256SUMS
cd build/hw
if [[ ! -f project/qsfp_counter.runs/impl_1/.write_device_image.end.rst ]]; then
    mkdir -p upstream
    tar -xzf ../../vendor/v80_base.tar.gz -C upstream
    vivado -mode batch -source ../../scripts/hardware.tcl -log hardware.log -journal hardware.jou
fi
vivado -mode batch -source ../../scripts/export.tcl -log export.log -journal export.jou
sha256sum qsfp_counter.xsa project/qsfp_counter.runs/impl_1/top_wrapper_{boot.bif,boot.pdi,pld.pdi} > handoff.sha256
