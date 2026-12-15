# Run in build/hw with Vivado 2026.1. Base PL only. The LEDs are on PMC MIO.
set scripts [file dirname [file normalize [info script]]]
source $scripts/00_platform/create_base.tcl
source $scripts/00_platform/floorplan.tcl
source $scripts/10_hbm/derive_board_xdc.tcl
source $scripts/50_validation/report_address_map.tcl
set_param general.maxThreads 2
set workspace [pwd]
set proj $workspace/project
file mkdir reports
set platform [v80::create_base $workspace/upstream $proj qsfp_counter]
v80_derive_board_xdc $platform/xdc/impl.pins.xdc $workspace/board.xdc
v80_write_floorplan $workspace/floorplan.xdc {top_i/PF1 top_i/smbus_hier}
foreach name {board floorplan} {
    add_files -fileset constrs_1 -norecurse $workspace/$name.xdc
    set_property USED_IN_SYNTHESIS false [get_files $workspace/$name.xdc]
}
validate_bd_design
set cfg [get_property CONFIG.PS_PMC_CONFIG [get_bd_cells cips]]
foreach pin {26 27 28 30 31 32 34 35 36 38 39 40} {
    set attrs [dict get $cfg PMC_MIO$pin]
    if {"USAGE GPIO" ni $attrs || "DIRECTION out" ni $attrs} {
        error "Expected an output GPIO at PMC_MIO$pin, got $attrs"
    }
    puts "QSFP LED pin PMC_MIO$pin $attrs"
}
v80::report_address_map reports/addresses.tsv {cips/CPM_PCIE_NOC_0 cips/CPM_PCIE_NOC_1}
v80::add_wrapper
report_ip_status -file reports/ip_status.txt
source $scripts/implement.tcl
