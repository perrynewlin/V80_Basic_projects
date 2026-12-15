# Open the implementation run first. This reports the design and exports a
# final fixed XSA. It does not run implementation or connect to hardware.
source [file join [file dirname [info script]] .. 00_platform common.tcl]
proc v80::check_and_export {report_dir xsa_path} {
    if {![get_property segmented_configuration [current_project]]} {
        error "Enable segmented configuration before generating the design."
    }
    set run [one [get_runs -quiet impl_1] "implementation run"]
    if {[get_property PROGRESS $run] ne "100%" || [get_property NEEDS_REFRESH $run] ||
        ![string match {*write_device_image*Complete*} [get_property STATUS $run]]} {
        error "Use a current implementation completed through write_device_image."
    }
    file mkdir $report_dir
    report_timing_summary -delay_type min_max -report_unconstrained -file [file join $report_dir timing.txt]
    report_drc -file [file join $report_dir drc.txt]
    report_cdc -details -file [file join $report_dir cdc.txt]
    report_bus_skew -warn_on_violation -file [file join $report_dir bus_skew.txt]
    set setup [one [get_timing_paths -quiet -max_paths 1] "worst setup path"]
    set hold [one [get_timing_paths -quiet -hold -max_paths 1] "worst hold path"]
    foreach path [list $setup $hold] {
        if {[get_property SLACK $path] < 0} {error "Timing failed."}
    }
    if {[llength [get_drc_violations -quiet -filter {SEVERITY == Error || SEVERITY == "Critical Warning"}]]} {
        error "Resolve all DRC errors and critical warnings before export."
    }
    set fd [open [file join $report_dir timing.txt]]
    set summary [read $fd]
    close $fd
    if {[string first "All user specified timing constraints are met." $summary] < 0} {
        error "Check the timing summary, including pulse width."
    }
    set fd [open [file join $report_dir bus_skew.txt]]
    set skew [read $fd]
    close $fd
    if {[string first "VIOLATED" $skew] >= 0} {error "Bus skew violation."}
    if {[file exists $xsa_path]} {error "Use a new XSA output path."}
    write_hw_platform -fixed $xsa_path
    validate_hw_platform -verbose $xsa_path
    return [dict create xsa $xsa_path setup_ns [get_property SLACK $setup] hold_ns [get_property SLACK $hold]]
}
