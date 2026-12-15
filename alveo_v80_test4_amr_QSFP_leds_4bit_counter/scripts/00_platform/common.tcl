# Source in Vivado Tcl. Loading this library has no design-side effects.
namespace eval v80 {
    variable part xcv80-lsva4737-2MHP-e-S
    variable tool_release 2026.1

    proc one {objects label} {
        if {[llength $objects] != 1} {
            error "Expected exactly one $label; found [llength $objects]: $objects"
        }
        return [lindex $objects 0]
    }

    proc require_tool {} {
        variable tool_release
        variable part
        if {[version -short] ne $tool_release} {
            error "Use Vivado $tool_release with this reference."
        }
        return [one [get_parts -quiet $part] "licensed V80 part $part"]
    }

}
