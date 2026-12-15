# Read source PDI metadata with the caller's matching Bootgen on PATH.
# tclsh scripts/40_management/pdi_metadata.tcl BOOT_WITH_AMC.pdi APPLICATION_PL.pdi
# Checks the CONFIG_MASTER pair in the pinned 2026.1 Bootgen output.
proc v80_read_image_headers {output} {
    set rows {}
    set current {}
    foreach line [split $output \n] {
        if {[regexp {^\s*IMAGE HEADER \(([^)]+)\)} $line -> name]} {
            if {$current ne ""} {lappend rows $current}
            set current [dict create name $name]
        } elseif {$current ne ""} {
            foreach {field expression} {
                node {^\s*id \(0x18\)\s*:\s*(0x[0-9a-fA-F]+)}
                uid {\sunique_id \(0x24\)\s*:\s*(0x[0-9a-fA-F]+)}
                parent {^\s*parent_unique_id \(0x28\)\s*:\s*(0x[0-9a-fA-F]+)}
                attributes {\sattributes \(0x0c\)\s*:\s*(0x[0-9a-fA-F]+)}
            } {
                if {[regexp -nocase $expression $line -> value]} {
                    dict set current $field [expr {$value + 0}]
                }
            }
        }
    }
    if {$current ne ""} {lappend rows $current}
    if {![llength $rows]} {error "Bootgen did not report image headers in the expected format."}
    return $rows
}

if {[llength $argv] != 2} {error "Supply the plain boot PDI and the separate PL PDI."}
foreach path $argv role {boot pl} {
    set path [file normalize $path]
    if {![file isfile $path] || [file size $path] < 4096} {error "Missing or short $role PDI: $path"}
    set stream [open $path rb]
    try {set prefix [binary encode hex [read $stream 4]]} finally {close $stream}
    if {$prefix eq "16a5f792"} {error "Use the plain boot PDI, not an FPT flash wrapper."}
    puts [list ROLE $role PATH $path]
    puts [exec sha256sum -- $path]
    puts [exec bootgen -arch versal -read $path iht 2>@1]
    set headers [exec bootgen -arch versal -read $path ih 2>@1]
    puts $headers
    set images($role) [v80_read_image_headers $headers]
}
set candidates {}
foreach image $images(boot) {
    if {[dict get $image node] != 0x18700000} {continue}
    set name [dict get $image name]
    set uid [dict get $image uid]
    if {$name in {SUB_SYSTEM_BOOT_ SUB_SYSTEM_BOOT_MASTER} && $uid == 0 &&
        [dict get $image parent] == 0 && [dict get $image attributes] == 0} {continue}
    if {$name ne "CONFIG_MASTER" || $uid == 0 ||
        ([dict get $image attributes] & 0x1800) != 0x1800} {
        error "Unexpected boot image at node 0x18700000: $image"
    }
    lappend candidates $uid
}
if {[llength $candidates] != 1} {error "Expected one boot CONFIG_MASTER UID."}
set uid [lindex $candidates 0]
set pl [lindex $images(pl) 0]
if {[dict get $pl name] ne "CONFIG_MASTER" || [dict get $pl node] != 0x18700001 ||
    [dict get $pl uid] == 0 || [dict get $pl parent] != $uid} {
    error "The first PL image header does not match the boot CONFIG_MASTER UID."
}
puts [list parent_match 1 boot_uid [format 0x%08x $uid] expected_management_uuid [format %032x $uid]]
