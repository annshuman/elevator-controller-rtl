`timescale 1ns/1ps
module tb_elevator #(parameter M=4, O=3, C=2);
    wire clk, rst, done;
    wire [3:0] request, pending;
    wire [1:0] floor, target;
    wire [2:0] state;
    wire motor_up, motor_down, door_open, door_close;
    wire [31:0] openings;

    elevator_controller #(.MOVE_TICKS(M),.OPEN_TICKS(O),.CLOSE_TICKS(C)) dut(
        .clk(clk), .rst(rst), .request(request), .floor(floor), .target(target),
        .pending(pending), .state(state), .motor_up(motor_up),
        .motor_down(motor_down), .door_open(door_open), .door_close(door_close));
    elevator_stimulus stimulus(clk, rst, request, floor, pending, state,
                               motor_up, door_open, openings, done);
    elevator_checker #(.M(M), .O(O), .C(C)) checks(
        clk, rst, done, request, pending, floor, target, state,
        motor_up, motor_down, door_open, door_close, openings);
endmodule

module elevator_stimulus(
    output reg clk=0, rst=1,
    output reg [3:0] request=0,
    input wire [1:0] floor,
    input wire [3:0] pending,
    input wire [2:0] state,
    input wire motor_up, door_open,
    input wire [31:0] openings,
    output reg done=0
);
    always #5 clk = ~clk;
    task pulse(input reg [3:0] mask);
        @(negedge clk); request=mask;
        @(negedge clk); request=0;
    endtask
    task expect_open(input integer dest);
        while (!door_open) @(negedge clk);
        if (floor!=dest) $fatal(1,"Expected floor %0d, got %0d",dest,floor);
        while (door_open) @(negedge clk);
    endtask
    task reset_dut;
        @(negedge clk); rst=1;
        @(negedge clk); rst=0;
    endtask
    initial begin
        repeat(2) @(negedge clk); rst=0;
        pulse(4'b1000);
        wait(motor_up); pulse(4'b0110);
        expect_open(3); expect_open(1); expect_open(2);
        $display("PASS T1 busy capture, travel both directions, order 3/1/2");
        reset_dut;
        pulse(4'b1111);
        expect_open(0); expect_open(1); expect_open(2); expect_open(3);
        $display("PASS T2 simultaneous four-floor batch and same-floor stop");
        reset_dut;
        pulse(4'b1000); wait(motor_up); pulse(4'b0001); reset_dut;
        repeat(20) @(negedge clk);
        if ({state,floor,pending}!==0) $fatal;
        $display("PASS T3 reset during travel cancels active and queued work");
        // Two consecutive sampled requests for floor 0, second on dispatch.
        @(negedge clk); request=1; repeat(2) @(negedge clk); request=0;
        expect_open(0); expect_open(0);
        $display("PASS T4 dispatch-edge request retained");
        reset_dut;
        pulse(4'b1000); wait(motor_up); pulse(4'b0010); pulse(4'b0010);
        expect_open(3); expect_open(1);
        repeat(20) @(negedge clk);
        if (state!=0 || pending!=0 || floor!=1 || openings!=11) $fatal;
        $display("PASS T5 repeated pending calls merge");
        reset_dut;
        pulse(4'b0010); wait(motor_up); pulse(4'b0101);
        expect_open(1); expect_open(2); expect_open(0);
        $display("PASS T6 rotating priority selects floor 2 before floor 0");
        // Add custom pulse(...) and expect_open(...) calls above done.
        done=1;
    end
    initial begin #20000; $fatal(1,"Watchdog expired"); end
endmodule

module elevator_checker #(parameter M=4, O=3, C=2)(
    input wire clk, rst, done,
    input wire [3:0] request, pending,
    input wire [1:0] floor, target,
    input wire [2:0] state,
    input wire motor_up, motor_down, door_open, door_close,
    output reg [31:0] openings=0
);
    integer cycle=0, tracefile;
    integer prior_floor, prior_state, prior_target, age;
    bit history=0;
    always @(posedge clk) begin
        #1;
        cycle++;
        $fdisplay(tracefile,"%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d",cycle,rst,request,pending,state,floor,target,motor_up,motor_down,door_open,door_close);
        if (rst) begin
            if ({pending,state,floor,target,motor_up,motor_down,door_open,door_close} !== 0)
                $fatal(1,"Reset failed");
            history=0;
        end else begin
            if ((^{state,floor,target,pending}) === 1'bx || state>6)
                $fatal(1,"Undefined register or illegal state");
            if ({motor_up,motor_down,door_open,door_close} !==
                {(state==2),(state==3),(state==5),(state==6)})
                $fatal(1,"Output decoding failed");
            if (state==5 && (!history || prior_state!=5)) openings++;
            if (history) begin
                if (prior_state!=0 && target!=prior_target) $fatal(1,"Target changed");
                case (prior_state)
                    0: if (!(state==0 || state==1)) $fatal;
                    1: if (state != (prior_target>prior_floor ? 2 : prior_target<prior_floor ? 3 : 4)) $fatal;
                    2,3: if (age==M) begin
                        if (floor != prior_floor+(prior_state==2 ? 1 : -1)) $fatal(1,"Floor step");
                        if (state != (floor==target ? 4 : prior_state)) $fatal(1,"Arrival");
                    end else if (floor!=prior_floor || state!=prior_state) $fatal(1,"Early move");
                    4: if (state!=5 || floor!=target) $fatal;
                    5: if (state!=(age==O ? 6 : 5)) $fatal(1,"Open duration");
                    6: if (state!=(age==C ? 0 : 6)) $fatal(1,"Close duration");
                endcase
                if (prior_state!=2 && prior_state!=3 && floor!=prior_floor) $fatal;
            end
            if (!history || state!=prior_state || floor!=prior_floor) age=1;
            else age++;
            prior_floor=floor; prior_target=target; prior_state=state; history=1;
        end
    end
    initial begin
        tracefile=$fopen("trace.csv","w");
        if (!tracefile) $fatal(1,"Cannot open trace");
        $fdisplay(tracefile,"cycle,rst,request,pending,state,floor,target,up,down,open,close");
        wait(done);
        $display("ALL TESTS PASSED");
        $fclose(tracefile);
        $finish;
    end
endmodule
