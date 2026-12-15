# Check the deployed pin assignments on the implemented V80 base.
source [file join [file dirname [info script]] .. 00_platform common.tcl]
proc v80::check_hbm_hard_blocks {{noc_path top_i/axi_noc_cips}} {
    for {set stack 0} {$stack < 2} {incr stack} {
        set base $noc_path/inst/MC_hbmc/inst/hbm_st$stack
        set site HBM_IO_MS_X${stack}Y0
        foreach {suffix location} [list I_hbm_io_ms $site I_hbm_phy_ms HBM_PHY_MS_X${stack}Y0 I_hpll HPLL_X${stack}Y0] {
            set cell [one [get_cells -quiet $base/$suffix] "HBM stack $stack $suffix"]
            if {[get_property LOC $cell] ne $location || ![get_property IS_LOC_FIXED $cell]} {
                error "Unexpected HBM stack hard-block placement: $cell"
            }
            if {$suffix eq "I_hbm_io_ms" && [get_property BEL $cell] ne "HBM_IO_MS.HBM_IO_MS"} {
                error "Unexpected dedicated HBM I/O BEL on $cell"
            }
        }
        set balls [lindex {{N19 N18} {N37 N38}} $stack]
        foreach polarity {p n} pad {0 1} ball $balls {
            set port [one [get_ports -quiet hbm_ref_clk_${stack}_clk_$polarity] "HBM refclock"]
            set leaf [get_pins -quiet -leaf -of_objects [get_nets -quiet -segments -of_objects $port]]
            set pin_function [get_property PIN_FUNC [get_package_pins $ball]]
            if {[get_property LOC $port] ne $site || [get_property PACKAGE_PIN $port] ne $ball ||
                $leaf ne "$base/I_hbm_io_ms/HBM_IO_MS_CORE_C4CCIO_PAD$pad" ||
                $pin_function ne "C4CCIO_PAD${pad}_${stack}_[expr {800+$stack}]"} {
                error "HBM refclock does not reach the expected dedicated package pad: $port"
            }
        }
        for {set i 0} {$i < 8} {incr i} {
            set channel [expr {8*$stack + $i}]
            foreach {suffix type} {I_hbm_mc HBM_MC I_hbm_phy_chnl HBM_PHY_CHNL I_hbm_io_chnl HBM_IO_CHNL} {
                set cell [one [get_cells -quiet $base/I_hbm_chnl$i/$suffix] "HBM channel $channel $suffix"]
                if {[get_property LOC $cell] ne "${type}_X${channel}Y0" || ![get_property IS_LOC_FIXED $cell]} {
                    error "Unexpected HBM channel hard-block placement: $cell"
                }
            }
        }
    }
    puts "Both HBM stacks, all 16 channel hard-block groups and all four dedicated pads passed."
}
