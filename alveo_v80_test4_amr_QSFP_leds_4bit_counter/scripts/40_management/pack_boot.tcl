# tclsh scripts/40_management/pack_boot.tcl BOOT.bif PL.pdi amc.elf isospec.cdo NEW_DIR
# BIF sequence follows AMD AMR fw/AMC/scripts/build.sh. MIT, AMD 2025-2026.
# Produces a plain boot PDI for JTAG and verifies it against the separate PL.
if {[llength $argv] != 5} {
    error "Supply BOOT.bif PL.pdi amc.elf isospec.cdo and a new output directory."
}
lassign $argv boot_bif pl_pdi elf isolation out
foreach input {boot_bif pl_pdi elf isolation} {
    set value [file normalize [set $input]]
    if {![file isfile $value] || [regexp {["\r\n]} $value]} {
        error "Invalid $input path."
    }
    set $input $value
}
set out [file normalize $out]
if {[file exists $out] || [regexp {["\r\n]} $out]} {error "Use a new output directory."}
set metadata_checker [file join [file dirname [file normalize [info script]]] pdi_metadata.tcl]
set fd [open $boot_bif r]
try {set bif [read $fd]} finally {close $fd}
regsub -all {(?n)^\s*#[^\n]*|//[^\n]*} $bif {} bif
if {![regexp -nocase {\mbootloader\M} $bif] || [regexp -nocase {file\s*=[^\n{}]*\.cfi} $bif]} {
    error "Supply the implemented management boot BIF with PLM and without a fabric CFI."
}
set fd [open $elf rb]
try {set elf_header [binary encode hex [read $fd 20]]} finally {close $fd}
if {![string match 7f454c460101* $elf_header] || [string range $elf_header 36 39] ne "2800"} {
    error "Use a little-endian ARM ELF32 produced by the matching V80 AMC BSP."
}
file mkdir $out
set overlay [file join $out hardware_boot_overlay.pdi]
set original_dir [pwd]
try {
    cd [file dirname $boot_bif]
    puts [exec bootgen -arch versal -image $boot_bif -overlay_cdo $isolation -o $overlay 2>@1]
} finally {cd $original_dir}
set combined_bif [file join $out boot_with_amc.bif]
set fd [open $combined_bif {WRONLY CREAT EXCL}]
try {
    puts $fd [format {all:
{
    image { { type=bootimage, file="%s" } }
    image { id=0x1c000006, name=amr_subsystem, delay_handoff
        { core=r5-0, file="%s" } }
}} $overlay $elf]
} finally {close $fd}
set boot [file join $out boot_with_amc.pdi]
puts [exec bootgen -arch versal -image $combined_bif -o $boot 2>@1]
puts [exec [info nameofexecutable] $metadata_checker $boot $pl_pdi 2>@1]
puts [list packaged_plain_boot $boot separate_pl $pl_pdi]
