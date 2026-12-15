#!/usr/bin/env bash
# Run inside scripts/tools.sh. Use the final hardware export and its own
# boot BIF, since the XSA can contain more than one PDI.
set -euo pipefail
root=$PWD
hw=$root/build/hw
impl=$hw/project/qsfp_counter.runs/impl_1
xsa=$hw/qsfp_counter.xsa
sha256sum -c vendor/SHA256SUMS
(cd "$hw" && sha256sum -c handoff.sha256)

# Cache the BSP by implemented XSA, pinned build recipe and installed tools.
fw=$root/build/firmware
mkdir -p "$fw"
cd "$fw"
bsp_build=amc_bsp/libsrc/build_configs/gen_bsp
rtos_config=$bsp_build/include/FreeRTOSConfig.h
key=$( { sha256sum "$xsa" "$root/scripts/firmware.sh"
         vivado -version
         empyro --version
       } | sha256sum | cut -d' ' -f1 )
if [[ ! -f bsp.ok || $(cat bsp.ok) != "$key" || ! -f amc_bsp/lib/libfreertos.a || ! -f $rtos_config ]]; then
    rm -rf -- sdt amc_bsp bsp.ok
    sdtgen -eval "sdtgen set_dt_param -xsa {$xsa} -dir {$fw/sdt}; generate_sdt"
    empyro repo -st "$XILINX_VITIS/data/embeddedsw"
    empyro create_bsp -t empty_application -w amc_bsp -s "$fw/sdt/system-top.dts" \
        -p psv_cortexr5_0 -o freertos
    for library in xilfpga xilloader xilpm; do
        empyro config_bsp -d amc_bsp -al "$library"
    done
    for setting in freertos_support_static_allocation:true freertos_tick_rate:1000 freertos_total_heap_size:131072; do
        empyro config_bsp -d amc_bsp -st freertos "$setting"
    done
    # Vitis 2026.1's build_bsp requests 22 workers. Build the configured
    # project directly so the BSP and AMC both use at most two.
    cmake -S amc_bsp -B "$bsp_build" -DSUBDIR_LIST=ALL
    cmake --build "$bsp_build" --parallel 2
    cmake --install "$bsp_build" > bsp-install.log
fi

# Vitis 2026.1 can leave the exported header one configuration behind.
# Give AMC the same generated settings that compiled libfreertos.a.
if ! grep -Eq 'configTICK_RATE_HZ[[:space:]]+\(1000\)' "$rtos_config" ||
   ! grep -Eq 'configTOTAL_HEAP_SIZE[[:space:]]+\(\(size_t\)131072\)' "$rtos_config" ||
   ! grep -Eq 'configSUPPORT_STATIC_ALLOCATION[[:space:]]+1' "$rtos_config"; then
    echo "Unexpected FreeRTOS settings in $rtos_config" >&2
    exit 1
fi
cp "$rtos_config" amc_bsp/include/FreeRTOSConfig.h
echo "$key" > bsp.ok

rm -rf -- fw binary package
tar -xzf "$root/vendor/amc.tar.gz"
patch --batch --fuzz=0 -d fw/AMC -p1 < "$root/src/amc.patch"
cp "$root"/src/qsfp_counter.{c,h} fw/AMC/src/
cmake -S fw/AMC -B binary -DPROFILE=v80 -DOS=freertos10_xilinx \
    -DBSP_DIR="$fw" -DCMAKE_BUILD_TYPE=Debug -DCMAKE_POLICY_VERSION_MINIMUM=3.7
cmake --build binary --parallel 2
armr5-none-eabi-nm -S binary/amc.elf > binary/symbols.txt
grep -w qsfp_counter_run binary/symbols.txt
grep -E ' 00020000 [bB] ucHeap$' binary/symbols.txt
if grep -w iLoadPdiOnPowerUp binary/symbols.txt; then
    echo "Unexpected flash autoload routine" >&2
    exit 1
fi
armr5-none-eabi-size binary/amc.elf
tclsh "$root/scripts/40_management/pack_boot.tcl" \
    "$impl/top_wrapper_boot.bif" "$impl/top_wrapper_pld.pdi" binary/amc.elf \
    fw/AMC/scripts/v80/isospec.cdo package | tee bootgen.log

cd "$root"
mkdir -p images
cp "$fw/package/boot_with_amc.pdi" images/qsfp_counter_boot.pdi
cp "$impl/top_wrapper_pld.pdi" images/v80_base_pl.pdi
cp "$fw/binary/amc.elf" images/amc.elf
cp "$xsa" images/qsfp_counter.xsa
grep '^parent_match 1 ' "$fw/bootgen.log" > images/pair.txt
(cd images && sha256sum qsfp_counter_boot.pdi v80_base_pl.pdi amc.elf qsfp_counter.xsa pair.txt > SHA256SUMS)
sha256sum src/* scripts/*.sh scripts/*.tcl scripts/*/*.tcl vendor/*.tar.gz > "$fw/inputs.sha256"
