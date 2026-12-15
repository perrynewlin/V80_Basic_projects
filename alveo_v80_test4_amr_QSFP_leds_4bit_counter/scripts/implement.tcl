# The two DDR PHYs are regenerated during opt_design. Limit concurrency on
# this host for that nested synthesis as well as for the project IP.
set_param general.maxThreads 2
launch_runs impl_1 -to_step write_device_image -jobs 1
wait_on_run impl_1
puts "Implementation: [get_property STATUS [get_runs impl_1]]"
if {![string match {*write_device_image*Complete*} [get_property STATUS [get_runs impl_1]]]} {
    error "Implementation failed, see the run logs."
}
close_project
