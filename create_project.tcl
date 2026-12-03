# Run from a clean Vivado 2024 session. Default part requires 7-series support.
set root [file normalize [file join [file dirname [info script]] ..]]
set part xc7a35tcpg236-1
if {[info exists ::env(ELEVATOR_PART)]} {set part $::env(ELEVATOR_PART)}
set project_dir [file join $root build elevator_modular]
if {[file exists [file join $project_dir elevator.xpr]]} {
    open_project [file join $project_dir elevator.xpr]
} else {
    create_project elevator $project_dir -part $part
    add_files -norecurse [file join $root rtl elevator_controller.v]
    add_files -fileset sim_1 -norecurse [file join $root sim tb_elevator.sv]
    set_property top elevator_controller [get_filesets sources_1]
    set_property top tb_elevator [get_filesets sim_1]
    set_property target_simulator XSim [current_project]
    set_property xsim.simulate.runtime 0ns [get_filesets sim_1]
    update_compile_order -fileset sources_1
    update_compile_order -fileset sim_1
}
