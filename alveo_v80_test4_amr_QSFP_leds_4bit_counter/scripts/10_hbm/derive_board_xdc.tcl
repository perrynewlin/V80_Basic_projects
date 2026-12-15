# Remove the four generic HBM pin assignments when generating the project XDC.
proc v80_derive_board_xdc {input output} {
    set expected {
        hbm_ref_clk_0_clk_p N18 hbm_ref_clk_0_clk_n N19
        hbm_ref_clk_1_clk_p N38 hbm_ref_clk_1_clk_n N37
    }
    set fd [open $input rb]
    try {set source [read $fd]} finally {close $fd}
    set removed {}
    set kept {}
    foreach line [split $source \n] {
        if {[string first PACKAGE_PIN $line] >= 0 &&
            [regexp {^\s*set_property -dict \{\s*PACKAGE_PIN\s+(\w+)\s*\}\s+\[get_ports "(hbm_ref_clk_[01]_clk_[pn])"\]} $line -> ball port]} {
            if {[dict exists $removed $port] || [dict get $expected $port] ne $ball} {
                error "Unexpected HBM pin assignment: $line"
            }
            dict set removed $port $ball
        } else {
            lappend kept $line
        }
    }
    if {[dict size $removed] != 4} {error "Expected all four pinned HBM statements."}
    set fd [open $output {WRONLY CREAT EXCL}]
    fconfigure $fd -translation binary
    try {puts -nonewline $fd [join $kept \n]} finally {close $fd}
    return $removed
}
