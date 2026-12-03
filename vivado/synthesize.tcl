set root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {source [file join $root vivado create_project.tcl]}
launch_runs synth_1 -jobs 2
wait_on_run synth_1
if {[get_property PROGRESS [get_runs synth_1]] ne "100%"} {error "Check synth_1 run log"}
open_run synth_1
file mkdir [file join $root build reports]
report_utilization -file [file join $root build reports utilization.rpt]
