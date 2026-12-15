# Write the selected address spaces after BD validation.
source [file join [file dirname [info script]] .. 00_platform common.tcl]
proc v80::report_address_map {output master_paths} {
    set fd [open $output {WRONLY CREAT EXCL}]
    try {
        puts $fd "MASTER\tSEGMENT\tOFFSET\tRANGE"
        foreach path $master_paths {
            set space [one [get_bd_addr_spaces -quiet $path] "address space $path"]
            foreach segment [lsort [get_bd_addr_segs -quiet -of_objects $space]] {
                puts $fd [join [list $space $segment [get_property OFFSET $segment] [get_property RANGE $segment]] \t]
            }
        }
    } finally {close $fd}
}
