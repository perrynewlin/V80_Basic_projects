# Run the loader with simulated XSDB commands and an empty test file.
source scripts/boot.tcl
file mkdir build/mock/images
cd build/mock
close [open images/qsfp_counter_boot.pdi w]
rename puts print_result
proc puts {args} {}

proc jtag {args} {
    return {{idcode 14d2f093 is_pdi_programmable 1 jtag_cable_serial ABC node_id 17}}
}
proc targets {arg} {
    if {$arg eq "-target-properties"} {
        if {$::scenario eq "late_dpc" && [incr ::scans] < 4} {
            return {{name XCV80 jtag_cable_serial ABC target_id 6}}
        }
        if {$::scenario eq "ambiguous"} {
            return {{name XCV80 jtag_cable_serial ABC target_id 6}
                    {name DPC target_ctx port-ABC-14d2f093-01 target_id 5}
                    {name DPC target_ctx port-ABC-14d2f093-02 target_id 7}}
        }
        return {{name DPC target_ctx port-ABC-14d2f093-01 target_id 5}
                {name XCV80 jtag_cable_serial ABC target_id 6}}
    }
    set ::target $arg
}
proc mrd {args} {
    if {$::target != 5} {error "Expected DPC"}
    return [dict get $::regs [lindex $args 3]]
}
proc mwr {size width reg value} {
    if {$::target != 5 || $reg ni {0xf1260200 0xf1110004}} {error "Unexpected write"}
    lappend ::events write
    if {$::scenario ne "bad_readback"} {dict set ::regs $reg $value}
}
proc rst {type kind} {
    if {$::target != 6 || $kind ne "pmc-srst" ||
        [dict get $::regs 0xf1110004] != 0 ||
        [dict get $::regs 0xf1260200] != 0x108} {error "Unsafe reset"}
    lappend ::events reset
}
proc device {op flag node args} {
    if {$flag ne "-jtag-target" || $node != 17} {error "Wrong JTAG device"}
    if {$op eq "status"} {
        if {$::scenario eq "busy"} {return "JTAG STATUS: 0x00000000c"}
        return "JTAG STATUS: 0x000000008"
    }
    if {$op ne "program" || $args ne [list [file normalize images/qsfp_counter_boot.pdi]]} {
        error "Wrong PDI"
    }
    lappend ::events program
}
proc after {args} {}
proc glob {args} {
    if {$::scenario eq "attached"} {return {ffff:ff:00.0}}
    return {}
}

foreach {scenario expected pattern} {
    inventory {} {}
    wrong_cable {} {*not known*}
    ambiguous {} {*Expected one DPC*}
    late_dpc {write write reset program} {}
    attached {} {*still attached*}
    bad_readback {write write} {*did not latch*}
    busy {write write reset} {*Timed out*}
    success {write write reset program} {}
} {
    set scans 0
    set regs {0xf1260204 0x888 0xf1260200 0x8108 0xf1110004 1}
    set events {}
    set action [expr {$scenario eq "inventory" ? "check" : "boot"}]
    set serial [expr {$scenario eq "wrong_cable" ? "XYZ" : "ABC"}]
    set failed [catch {load_counter $action $serial ffff:ff:00} reason]
    if {$events ne $expected || $failed != ($pattern ne "") ||
        ($failed && ![string match $pattern $reason])} {
        error "$scenario failed with events $events and result $reason"
    }
}
file delete images/qsfp_counter_boot.pdi
print_result "PASS: simulated XSDB target, PCI detach, boot selection, readiness and boot image"
