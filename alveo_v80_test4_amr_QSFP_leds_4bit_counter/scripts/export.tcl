# Reopen the finished project, check the physical implementation, then export.
set scripts [file dirname [file normalize [info script]]]
source $scripts/10_hbm/check_hard_blocks.tcl
source $scripts/50_validation/check_and_export.tcl
set_param general.maxThreads 2
v80::require_tool
open_project project/qsfp_counter.xpr
open_run impl_1
v80::check_hbm_hard_blocks
report_clocks -file reports/clocks.txt
report_route_status -file reports/route_status.txt
set fd [open reports/route_status.txt]
set status [read $fd]
close $fd
foreach {label key} {{routable nets} total {fully routed nets} routed {nets with routing errors} errors} {
    if {![regexp [format {# of %s[. ]+:[ ]+([0-9]+)} $label] $status -> $key]} {
        error "Missing route statistic: $label"
    }
}
if {$routed != $total || $errors != 0} {error "Incomplete routing: $status"}
puts [v80::check_and_export [pwd]/reports [pwd]/qsfp_counter.xsa]
close_project
