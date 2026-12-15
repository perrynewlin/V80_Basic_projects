# Invoke only after an interrupted implementation and all its children have stopped.
set scripts [file dirname [file normalize [info script]]]
source $scripts/00_platform/common.tcl
v80::require_tool
set_param general.maxThreads 2
open_project project/qsfp_counter.xpr
set syn [get_runs synth_1]
puts "Synthesis: [get_property STATUS $syn], stale: [get_property NEEDS_REFRESH $syn]"
if {[get_property PROGRESS $syn] ne "100%" || [get_property NEEDS_REFRESH $syn]} {
    error "No current synthesis checkpoint."
}
puts "Last implementation state: [get_property STATUS [get_runs impl_1]]"
reset_runs impl_1
source $scripts/implement.tcl
