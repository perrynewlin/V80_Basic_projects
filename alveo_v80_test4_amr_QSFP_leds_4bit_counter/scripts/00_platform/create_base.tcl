# Library. Run in a fresh Vivado process, source, then call v80::create_base.
source [file join [file dirname [info script]] common.tcl]
proc v80::create_base {hardware_repo project_dir {project_name v80_design}} {
    set part [require_tool]
    set hardware_repo [file normalize $hardware_repo]
    set platform [file join $hardware_repo alveo_v80 platforms v80_base]
    set config [file join $platform scripts config_bd.tcl]
    if {![file isfile $config] || [file exists $project_dir] || [llength [get_projects -quiet]]} {
        error "Provide the verified hardware source, a new project directory and a fresh Vivado process."
    }
    set_param bd.noc.shareMemoryMaps false
    create_project $project_name $project_dir -part $part
    set board [get_board_parts -quiet *:v80:* -latest_file_version]
    if {[llength $board] == 1} {set_property board_part $board [current_project]}
    set_property ip_repo_paths [list [file join $platform ip]] [current_project]
    update_ip_catalog
    set_property segmented_configuration true [current_project]
    # Upstream config_bd.tcl uses the global proj_name for the BD name.
    set ::proj_name top
    uplevel #0 [list source $config]
    one [get_bd_cells -quiet cips] "CIPS instance"
    one [get_bd_cells -quiet PF1/smartconnect_pf1] "PF1 SmartConnect"
    return $platform
}

proc v80::add_wrapper {{design top}} {
    validate_bd_design
    save_bd_design
    set bd [one [get_files -quiet $design.bd] "saved $design.bd"]
    generate_target all $bd
    add_files -norecurse [make_wrapper -files $bd -top]
    set_property top ${design}_wrapper [current_fileset]
    update_compile_order -fileset sources_1
}
