# Four-floor elevator controller
BML Munjal University · Anshuman and Chirag · RTL project

## Start in Vivado 2024
1. Extract the ZIP into a short, writable folder, for example C:/rtl. Open Vivado with no project open.
2. In the Tcl Console, enter `cd {C:/rtl/Elevator_RTL}` (adjust to the extracted folder). Run `source vivado/create_project.tcl`. This creates build/elevator_modular/elevator.xpr. Later, double-click the XPR to reopen it. The default Artix-7 part is xc7a35tcpg236-1. If your lab uses another installed part, set `set ::env(ELEVATOR_PART) your_part_name` before first creation.
3. Run `source vivado/simulate.tcl`. Find six PASS lines and ALL TESTS PASSED in the simulation console. Click Zoom Fit or zoom to the first 500 ns. Set floor, target and state to unsigned decimal, request and pending to binary. The clock period is 10 ns. The CSV from XSim is written in its simulation working directory (normally build/elevator_modular/elevator.sim/sim_1/behav/xsim).
4. Save a screenshot of that first trip, with signal names and times visible, and the PASS transcript. Close Simulation, then choose RTL Analysis > Open Elaborated Design > Schematic. Select the top module and expand it to inspect its registers and decision logic. Capture that view for the final circuit page.
5. For a device-mapped version, run `source vivado/synthesize.tcl` once. Open Schematic in the synthesized design and inspect build/reports/utilization.rpt. This is an unconstrained synthesis exercise. No pins or board programming are needed.
6. Add locally captured Vivado evidence to the report or its appendix if the evaluator requires native screenshots. The delivered evidence is from Verilator. Keep each tool's evidence labeled.

## Quick live demo
Show reset at floor 0, request floor 3, and pause when request becomes 0110. Point to target=3 and pending=0110. Follow floor through 1 and 2 without opening there. At floor 3 point to motor_up dropping, then door_open and door_close. Follow the queued visits to 1 and 2. Jump to the last test for round-robin wraparound.

## Reproduce independently
From this directory on a system with Verilator 5, a C++ toolchain and make:
```sh
verilator --binary --timing -Wno-fatal --top-module tb_elevator rtl/elevator_controller.v sim/tb_elevator.sv
./obj_dir/Vtb_elevator
```
The bench writes trace.csv and prints its results. Timing parameters must be positive integers. For the fast corner, add -GM=1 -GO=1 -GC=1 to the build command. The bench watchdog and stimulus are sized for the default and fast configurations.

## Module hierarchy
Expand **Design Sources > elevator_controller** to see the five RTL instances:

| Instance | Module | Role |
|---|---|---|
| requests | elevator_request_buffer | Pending bitmap and round-robin grant |
| datapath | elevator_floor_datapath | Floor and target registers, comparator |
| timer | elevator_timer | Movement and door interval counter |
| controller | elevator_fsm | Seven states and control sequencing |
| outputs | elevator_outputs | Motor and door command decoding |

In **Simulation Sources > tb_elevator**, expand **dut** to see the same RTL hierarchy. The **stimulus** instance drives the clock, reset and request pulses. The **checks** instance verifies timing and outputs and writes the trace. To add a custom test, insert calls in the `elevator_stimulus` initial block just above its `done=1;` line:

```systemverilog
reset_dut();
pulse(4'b0100);
expect_open(2);
pulse(4'b0010);
expect_open(1);
```
