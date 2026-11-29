`timescale 1ns/1ps
module tb_int_mult;
    parameter WIDTH = 8;
    parameter ARCH  = 0;
    parameter BASE  = 16;
    parameter NRAND = 2000; // number of random tests

    localparam EXH    = (WIDTH == 8);   // exhaustive test for 8-bit only
    localparam NDIR   = 12;  // number of directed tests
    localparam NTOTAL = EXH ? (1 << (2*WIDTH)) : (NDIR + NRAND);

    //  DUT
    reg                clk = 1'b0;
    reg                rst_n = 1'b0;     // active low reset
    reg                in_valid = 1'b0;  // input valid
    reg  [WIDTH-1:0]   a = 0, b = 0;
    wire               in_ready, out_valid;
    wire [2*WIDTH-1:0] p;   // output product

    always #5 clk = ~clk;   // 100 MHz

    // DUT instantiation
    int_mult_top #(.WIDTH(WIDTH), .ARCH(ARCH), .BASE(BASE)) dut (
        .clk(clk), .rst_n(rst_n),
        .in_valid(in_valid), .in_ready(in_ready), .a(a), .b(b),
        .out_valid(out_valid), .p(p)
    );

    // vectors
    localparam [WIDTH-1:0] MAX = {WIDTH{1'b1}};
    localparam [WIDTH-1:0] ALT = {(WIDTH/2){2'b01}};
    localparam [WIDTH-1:0] MSB = {1'b1, {(WIDTH-1){1'b0}}};

    // generates the operands for a particular test number k
    task get_vec(input integer k, output [WIDTH-1:0] va, output [WIDTH-1:0] vb);
        reg [127:0] r1, r2;
        begin
            if (EXH) begin   // exhaustive test
                va = k[WIDTH-1:0];
                vb = k >> WIDTH;
            end else if (k < NDIR) begin
                // 12 directed tests
                case (k)
                    0:  begin va = 0;       vb = 0;       end
                    1:  begin va = 0;       vb = MAX;     end
                    2:  begin va = MAX;     vb = 0;       end
                    3:  begin va = 1;       vb = 1;       end
                    4:  begin va = 1;       vb = MAX;     end
                    5:  begin va = MAX;     vb = 1;       end
                    6:  begin va = MAX;     vb = MAX;     end
                    7:  begin va = ALT;     vb = ~ALT;    end
                    8:  begin va = ALT;     vb = ALT;     end
                    9:  begin va = MSB;     vb = MSB;     end
                    10: begin va = MSB;     vb = MAX;     end
                    default: begin va = MAX - 1; vb = MAX; end
                endcase
            end else begin   // random tests
                r1 = {$random, $random, $random, $random};
                r2 = {$random, $random, $random, $random};
                va = r1[WIDTH-1:0];
                vb = r2[WIDTH-1:0];
            end
        end
    endtask

    // scoreboard
    reg [2*WIDTH-1:0] exp_q [0:NTOTAL-1];   // expected results, in order
    integer sent = 0;  // Number of test vectors generated and scheduled
    integer acc = 0;  // Number of input transactions accepted by DUT
    integer got = 0;  // Number of output transactions received
    integer errors = 0;  // Number of errors found
    integer cycle = 0, first_in = -1, first_out = -1;
    reg [WIDTH-1:0] na, nb;

    always @(posedge clk) begin
        cycle <= cycle + 1;
        if (rst_n) begin
            // record a transfer that happens on THIS edge
            if (in_valid && in_ready) begin
                exp_q[acc] <= a * b;                  // golden model
                acc        <= acc + 1;
                if (first_in < 0) first_in <= cycle;
            end

            // drive the next input (only if the current one is not stalled)
            if (!in_valid || in_ready) begin
                if (sent < NTOTAL && (($random & 3) != 0)) begin
                    get_vec(sent, na, nb);
                    a        <= na;
                    b        <= nb;
                    in_valid <= 1'b1;
                    sent     <= sent + 1;
                end else begin
                    in_valid <= 1'b0;
                end
            end

            // check every result
            if (out_valid) begin
                if (first_out < 0) first_out <= cycle;
                if (p !== exp_q[got]) begin
                    errors <= errors + 1;
                    if (errors < 10)
                        $display("ERROR #%0d: got %h, expected %h", got, p, exp_q[got]);
                end
                got <= got + 1;
            end
        end
    end

    //  control
    initial begin
        repeat (3) @(posedge clk);
        rst_n <= 1'b1;
        wait (got == NTOTAL);
        @(posedge clk);
        $display("WIDTH=%0d ARCH=%0d : %0d tests, %0d errors, latency=%0d cycles -> %s",
                 WIDTH, ARCH, NTOTAL, errors, first_out - first_in,
                 (errors == 0) ? "PASS" : "FAIL");
        $finish;
    end

    initial begin
        #(64'd200_000_000);
        $display("TIMEOUT: only %0d of %0d results received", got, NTOTAL);
        $finish;
    end
endmodule
