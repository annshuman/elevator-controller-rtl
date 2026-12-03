`timescale 1ns/1ps
module elevator_controller #(
    parameter integer MOVE_TICKS = 4, OPEN_TICKS = 3, CLOSE_TICKS = 2
)(
    input wire clk, rst,
    input wire [3:0] request, // synchronous pulses, bit n = floor n
    output wire [1:0] floor, target,
    output wire [3:0] pending,
    output wire [2:0] state,
    output wire motor_up, motor_down, door_open, door_close
);
    wire found, dispatch, above, below, step_up, step_down;
    wire move_done, open_done, close_done;
    wire [1:0] chosen, next_floor;
    wire [2:0] next_state;

    elevator_request_buffer requests(clk, rst, request, dispatch, chosen, pending, found);
    elevator_floor_datapath datapath(clk, rst, dispatch, chosen, step_up, step_down,
                                    floor, target, next_floor, above, below);
    elevator_timer #(.MOVE_TICKS(MOVE_TICKS), .OPEN_TICKS(OPEN_TICKS),
                     .CLOSE_TICKS(CLOSE_TICKS)) timer(
        clk, rst, state, next_state, move_done, open_done, close_done);
    elevator_fsm controller(clk, rst, found, above, below, next_floor == target,
                            move_done, open_done, close_done,
                            state, next_state, dispatch, step_up, step_down);
    elevator_outputs outputs(state, motor_up, motor_down, door_open, door_close);
endmodule

module elevator_request_buffer(
    input wire clk, rst,
    input wire [3:0] request,
    input wire dispatch,
    output reg [1:0] chosen,
    output reg [3:0] pending,
    output reg found
);
    reg [1:0] first, candidate;

    integer offset;
    always @* begin
        found = 0;
        chosen = first;
        for (offset = 0; offset < 4; offset = offset + 1) begin
            candidate = first + offset[1:0]; // two-bit wraparound
            if (!found && pending[candidate]) begin
                chosen = candidate;
                found = 1;
            end
        end
    end
    always @(posedge clk) begin
        if (rst) begin
            first <= 0;
            pending <= 0;
        end else if (dispatch) begin
            first <= chosen + 2'd1;
            pending <= (pending & ~(4'b0001 << chosen)) | request;
        end else pending <= pending | request;
    end
endmodule

module elevator_floor_datapath(
    input wire clk, rst, dispatch,
    input wire [1:0] chosen,
    input wire step_up, step_down,
    output reg [1:0] floor, target,
    output wire [1:0] next_floor,
    output wire above, below
);
    assign next_floor = step_up ? floor + 2'd1 : step_down ? floor - 2'd1 : floor;
    assign above = target > floor;
    assign below = target < floor;
    always @(posedge clk) begin
        if (rst) begin
            floor <= 0;
            target <= 0;
        end else begin
            floor <= next_floor;
            if (dispatch) target <= chosen;
        end
    end
endmodule

module elevator_timer #(
    parameter integer MOVE_TICKS = 4, OPEN_TICKS = 3, CLOSE_TICKS = 2
)(
    input wire clk, rst,
    input wire [2:0] state, next_state,
    output wire move_done, open_done, close_done
);
    localparam IDLE=3'd0, CHECK_REQUEST=3'd1, MOVE_UP=3'd2, MOVE_DOWN=3'd3,
               ARRIVED=3'd4, DOOR_OPEN=3'd5, DOOR_CLOSE=3'd6;
    localparam MAX_DOOR = OPEN_TICKS > CLOSE_TICKS ? OPEN_TICKS : CLOSE_TICKS;
    localparam MAX_TICKS = MOVE_TICKS > MAX_DOOR ? MOVE_TICKS : MAX_DOOR;
    localparam TIMER_BITS = MAX_TICKS > 1 ? $clog2(MAX_TICKS) : 1;
    reg [TIMER_BITS-1:0] elapsed;
    localparam [TIMER_BITS-1:0] MOVE_LAST = MOVE_TICKS - 1;
    localparam [TIMER_BITS-1:0] OPEN_LAST = OPEN_TICKS - 1;
    localparam [TIMER_BITS-1:0] CLOSE_LAST = CLOSE_TICKS - 1;
    assign move_done = elapsed == MOVE_LAST;
    assign open_done = elapsed == OPEN_LAST;
    assign close_done = elapsed == CLOSE_LAST;

    always @(posedge clk) begin
        if (rst || state != next_state) elapsed <= 0;
        else case (state)
            MOVE_UP, MOVE_DOWN: elapsed <= move_done ? 0 : elapsed + 1'b1;
            DOOR_OPEN: elapsed <= open_done ? 0 : elapsed + 1'b1;
            DOOR_CLOSE: elapsed <= close_done ? 0 : elapsed + 1'b1;
            default: elapsed <= 0;
        endcase
    end
endmodule

module elevator_fsm(
    input wire clk, rst, found, above, below, at_next_floor,
    input wire move_done, open_done, close_done,
    output reg [2:0] state, next_state,
    output wire dispatch, step_up, step_down
);
    localparam IDLE=3'd0, CHECK_REQUEST=3'd1, MOVE_UP=3'd2, MOVE_DOWN=3'd3,
               ARRIVED=3'd4, DOOR_OPEN=3'd5, DOOR_CLOSE=3'd6;
    assign dispatch = state == IDLE && found;
    assign step_up = state == MOVE_UP && move_done;
    assign step_down = state == MOVE_DOWN && move_done;

    always @(posedge clk) begin
        if (rst) state <= IDLE;
        else state <= next_state;
    end

    always @* begin
        next_state = state;
        case (state)
            IDLE: if (found) next_state = CHECK_REQUEST;
            CHECK_REQUEST: begin
                if (above) next_state = MOVE_UP;
                else if (below) next_state = MOVE_DOWN;
                else next_state = ARRIVED;
            end
            MOVE_UP, MOVE_DOWN: if (move_done && at_next_floor) next_state = ARRIVED;
            ARRIVED: next_state = DOOR_OPEN;
            DOOR_OPEN: if (open_done) next_state = DOOR_CLOSE;
            DOOR_CLOSE: if (close_done) next_state = IDLE;
            default: next_state = IDLE;
        endcase
    end
endmodule

module elevator_outputs(
    input wire [2:0] state,
    output wire motor_up, motor_down, door_open, door_close
);
    localparam IDLE=3'd0, CHECK_REQUEST=3'd1, MOVE_UP=3'd2, MOVE_DOWN=3'd3,
               ARRIVED=3'd4, DOOR_OPEN=3'd5, DOOR_CLOSE=3'd6;
    assign motor_up = state == MOVE_UP;
    assign motor_down = state == MOVE_DOWN;
    assign door_open = state == DOOR_OPEN;
    assign door_close = state == DOOR_CLOSE;

endmodule
