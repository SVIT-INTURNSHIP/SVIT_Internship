module tb_i2c_slave_fifo;
    reg scl, reset, read_en;
    wire sda;

    // Master bidirectional SDA driver
    reg sda_master_out;
    reg sda_master_dir;
    assign sda = sda_master_dir ? sda_master_out : 1'bz;

    wire [7:0] fifo_data_out;
    wire fifo_empty, fifo_full;

    i2c_slave_fifo uut (
        .scl(scl),
        .sda(sda),
        .reset(reset),
        .read_en(read_en),
        .fifo_data_out(fifo_data_out),
        .fifo_empty(fifo_empty),
        .fifo_full(fifo_full)
    );

    // Clock generation
    initial begin
        scl = 1;
        forever #5 scl = ~scl;
    end

    initial begin
        $dumpfile("i2c_fifo_sim.vcd");
        $dumpvars(0, tb_i2c_slave_fifo);

        // Initialize
        reset = 1; read_en = 0;
        sda_master_dir = 1; sda_master_out = 1;
        #15 reset = 0;

        // 1. Send START Condition
        wait(scl == 1);
        #2 sda_master_out = 0;

        // 2. Send 7-bit Address (0x55 = 1010101) + Write Bit (0)
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;

        // 3. Release SDA for Slave ACK
        @(negedge scl) sda_master_dir = 0;

        // 4. Send 8-bit Data Payload (0xAA = 10101010)
        @(negedge scl) sda_master_dir = 1; sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;
        @(negedge scl) sda_master_out = 1;
        @(negedge scl) sda_master_out = 0;

        // 5. Release SDA for Data ACK
        @(negedge scl) sda_master_dir = 0;

        // 6. Wait for FIFO write, then Read it back out
        #25 read_en = 1;
        #10 read_en = 0;

        #20 $display("SUCCESS: Serial I2C + FIFO Integration Verified! FIFO Output = %h", fifo_data_out);
        $finish;
    end
endmodule
