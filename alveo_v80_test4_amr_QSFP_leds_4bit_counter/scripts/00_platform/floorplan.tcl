# Keep the management and diagnostic hierarchies on the base SLR.
proc v80_write_floorplan {output slr0_cells} {
    set fd [open $output {WRONLY CREAT EXCL}]
    try {
        foreach {slr regions} {
            0 {CLOCKREGION_X0Y0:CLOCKREGION_X12Y0 CLOCKREGION_X0Y1:CLOCKREGION_X9Y4}
            1 {CLOCKREGION_X0Y5:CLOCKREGION_X9Y7}
            2 {CLOCKREGION_X0Y8:CLOCKREGION_X9Y10 CLOCKREGION_X0Y11:CLOCKREGION_X8Y11}
        } {
            set pblock v80_slr$slr
            puts $fd [list create_pblock $pblock]
            foreach region $regions {
                puts $fd [format {resize_pblock [get_pblocks %s] -add %s} $pblock $region]
            }
            puts $fd [format {set_property IS_SOFT FALSE [get_pblocks %s]} $pblock]
        }
        foreach cell $slr0_cells {
            puts $fd [format {add_cells_to_pblock [get_pblocks v80_slr0] [get_cells %s]} [list $cell]]
        }
    } finally {close $fd}
}
