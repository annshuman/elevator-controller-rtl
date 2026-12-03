set root [file normalize [file join [file dirname [info script]] ..]]
if {[current_project -quiet] eq ""} {source [file join $root vivado create_project.tcl]}
launch_simulation -simset sim_1 -mode behavioral
foreach signal {
    /tb_elevator/clk
    /tb_elevator/rst
    /tb_elevator/request
    /tb_elevator/dut/pending
    /tb_elevator/dut/target
    /tb_elevator/dut/floor
    /tb_elevator/dut/state
    /tb_elevator/dut/motor_up
    /tb_elevator/dut/motor_down
    /tb_elevator/dut/door_open
    /tb_elevator/dut/door_close
} { add_wave $signal }
run all
