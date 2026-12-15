# XSDB 2026.1. Use load.sh to verify the image and detach both PCI functions.
proc v80_cables {} {
    set devices {}
    foreach target [jtag targets -target-properties] {
        if {[dict exists $target idcode] &&
            [string equal -nocase [dict get $target idcode] 14d2f093] &&
            [dict exists $target is_pdi_programmable] &&
            [dict get $target is_pdi_programmable]} {
            dict lappend devices [dict get $target jtag_cable_serial] [dict get $target node_id]
        }
    }
    return $devices
}

proc v80_node {serial {polls 50}} {
    for {set i 0} {$i < $polls} {incr i} {
        set devices [v80_cables]
        if {[dict exists $devices $serial]} {break}
        if {$i + 1 < $polls} {after 100}
    }
    set nodes [dict get $devices $serial]
    if {[llength $nodes] != 1} {error "Expected one XCV80 on cable $serial"}
    return [lindex $nodes 0]
}

proc target_ids {serial pattern} {
    set ids {}
    foreach t [targets -target-properties] {
        if {![string match -nocase $pattern [dict get $t name]]} {continue}
        # The DPC may appear as a separate root in XSDB's target list.
        if {([dict exists $t jtag_cable_serial] && [dict get $t jtag_cable_serial] eq $serial) ||
            ($pattern eq "DPC" && [dict exists $t target_ctx] &&
             [string first "-$serial-14d2f093-" [dict get $t target_ctx]] >= 0)} {
            lappend ids [dict get $t target_id]
        }
    }
    return $ids
}

proc select_target {serial pattern} {
    # XSDB can publish the DPC after it has already listed the XCV80.
    for {set i 0} {$i < 50} {incr i} {
        set ids [target_ids $serial $pattern]
        if {[llength $ids]} {break}
        after 100
    }
    if {[llength $ids] != 1} {error "Expected one $pattern target for cable $serial"}
    targets [lindex $ids 0]
}

proc load_counter {action serial slot} {
    if {$action eq "list"} {
        dict for {cable nodes} [v80_cables] {puts "XCV80 cable serial: $cable"}
        return
    }
    if {$action ni {check boot} || $serial eq ""} {error "Use scripts/load.sh"}
    set pdi [file normalize images/qsfp_counter_boot.pdi]
    if {![file isfile $pdi]} {error "Build the boot PDI first"}
    v80_node $serial
    select_target $serial *xcv80*
    select_target $serial DPC
    set straps [mrd -value -size w 0xf1260204 1]
    if {($straps & 0xfff) != 0x888} {error "Expected V80 OSPI boot straps"}
    if {$action eq "check"} {return}
    if {![regexp {^[0-9a-f]{4}:[0-9a-f]{2}:[0-9a-f]{2}$} $slot] ||
        [llength [glob -nocomplain /sys/bus/pci/devices/$slot.*]]} {
        error "PCI slot is invalid or still attached to Linux"
    }

    # Save the original boot selection in the load log. Override JTAG for
    # this boot and clear the OSPI offset before the PMC reset.
    set mode [mrd -value -size w 0xf1260200 1]
    set offset [mrd -value -size w 0xf1110004 1]
    puts [format "Cable %s original BOOT_MODE_USER=0x%08x MULTIBOOT=0x%08x" $serial $mode $offset]
    flush stdout
    set jtag_mode [expr {($mode & ~0xf100) | 0x100}]
    mwr -size w 0xf1260200 $jtag_mode
    mwr -size w 0xf1110004 0
    if {([mrd -value -size w 0xf1260200 1] & ~0xf) != ($jtag_mode & ~0xf) ||
        [mrd -value -size w 0xf1110004 1] != 0} {error "JTAG selection did not latch"}
    select_target $serial *xcv80*
    rst -type pmc-srst
    for {set tries 0} {$tries < 100} {incr tries} {
        after 100
        if {[catch {
            set node [v80_node $serial 1]
            set status [device status -jtag-target $node -slr 0 -hex jtag_status]
        }]} {continue}
        # Master SLR in JTAG mode with SBI enabled and idle.
        if {[regexp {^JTAG STATUS: (0x[[:xdigit:]]+)} $status -> bits] &&
            ($bits & 0x70000f00c) == 8} {
            device program -jtag-target $node $pdi
            puts "Programmed $pdi"
            return
        }
    }
    error "Timed out waiting for the V80 JTAG boot interface"
}

if {[file normalize [info script]] eq [file normalize $argv0]} {
    lassign $argv action serial slot
    connect -url tcp:127.0.0.1:3121
    try {
        load_counter $action $serial $slot
    } finally {
        disconnect
    }
}
