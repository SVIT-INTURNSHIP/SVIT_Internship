// ==========================================
// SUBMODULE: 8x8 FIFO Memory
// ==========================================
module fifo (
    input wire clk,
    input wire reset,
    input wire write_en,
    input wire read_en,
    input wire [7:0] data_in,
    output reg [7:0] data_out,
    output wire empty,
    output wire full
);
    reg [7:0] memory [0:7];
    reg [2:0] write_ptr;
    reg [2:0] read_ptr;
    reg [3:0] count;

    assign empty = (count == 4'd0);
    assign full  = (count == 4'd8);

    always @(posedge clk) begin
        if (reset) begin
            write_ptr <= 3'd0;
            read_ptr  <= 3'd0;
            count     <= 4'd0;
            data_out  <= 8'd0;
        end else begin
            if (write_en && !full) begin
                memory[write_ptr] <= data_in;
                write_ptr <= write_ptr + 1'b1;
            end
            if (read_en && !empty) begin
                data_out <= memory[read_ptr];
                read_ptr <= read_ptr + 1'b1;
            end
            if (write_en && !full && !(read_en && !empty))
                count <= count + 1'b1;
            else if (read_en && !empty && !(write_en && !full))
                count <= count - 1'b1;
        end
    end
endmodule

// ==========================================
// TOP MODULE: Serial I2C Slave + FIFO
// ==========================================
module i2c_slave_fifo (
    input wire scl,
    inout wire sda,             // Bidirectional serial data & ACK line
    input wire reset,
    input wire read_en,         // Parallel read enable for FIFO output
    output wire [7:0] fifo_data_out,
    output wire fifo_empty,
    output wire fifo_full
);

    // State Machine States
    parameter IDLE       = 3'b000;
    parameter CATCH_ADDR = 3'b001;
    parameter SEND_ACK_1 = 3'b010;
    parameter CATCH_DATA = 3'b011;
    parameter SEND_ACK_2 = 3'b100;
    parameter WRITE_FIFO = 3'b101;

    reg [2:0] state;
    reg [7:0] shift_reg;
    reg [2:0] bit_count;
    reg start_flag;

    // Bidirectional SDA Control (0 = Listen, 1 = Talk)
    reg sda_out;
    reg sda_dir;
    assign sda = (sda_dir == 1'b1) ? sda_out : 1'bz;

    // Internal FIFO Connections
    reg write_en;
    reg [7:0] data_to_fifo;

    fifo u_data_fifo (
        .clk(scl),
        .reset(reset),
        .write_en(write_en),
        .read_en(read_en),
        .data_in(data_to_fifo),
        .data_out(fifo_data_out),
        .empty(fifo_empty),
        .full(fifo_full)
    );

    // Detect I2C START Condition (SDA falls while SCL is HIGH)
    always @(negedge sda) begin
        if (scl == 1'b1 && sda_dir == 1'b0)
            start_flag <= 1'b1;
        else
            start_flag <= 1'b0;
    end

    // Main Serial State Machine
    always @(posedge scl or posedge reset) begin
        if (reset) begin
            state      <= IDLE;
            shift_reg  <= 8'd0;
            bit_count  <= 3'd0;
            sda_dir    <= 1'b0;
            sda_out    <= 1'b1;
            write_en   <= 1'b0;
            data_to_fifo <= 8'd0;
        end else begin
            write_en <= 1'b0; // Default off

            case (state)
                IDLE: begin
                    sda_dir <= 1'b0;
                    if (start_flag) begin
                        state     <= CATCH_ADDR;
                        bit_count <= 3'd0;
                    end
                end

                CATCH_ADDR: begin
                    shift_reg <= {shift_reg[6:0], sda};
                    bit_count <= bit_count + 1'b1;
                    if (bit_count == 3'd7)
                        state <= SEND_ACK_1;
                end

                SEND_ACK_1: begin
                    // Match 7-bit Slave Address: 7'b1010101 (0x55)
                    if (shift_reg[7:1] == 7'b1010101) begin
                        sda_dir <= 1'b1; // Take control of SDA
                        sda_out <= 1'b0; // Pull LOW for ACK
                        if (shift_reg[0] == 1'b0) begin
                            state     <= CATCH_DATA;
                            bit_count <= 3'd0;
                        end else begin
                            state <= IDLE;
                        end
                    end else begin
                        state <= IDLE;
                    end
                end

                CATCH_DATA: begin
                    sda_dir   <= 1'b0; // Release SDA to listen for data
                    shift_reg <= {shift_reg[6:0], sda};
                    bit_count <= bit_count + 1'b1;
                    if (bit_count == 3'd7)
                        state <= SEND_ACK_2;
                end

                SEND_ACK_2: begin
                    sda_dir <= 1'b1; // Take control of SDA
                    sda_out <= 1'b0; // Pull LOW for Data ACK
                    state   <= WRITE_FIFO;
                end

                WRITE_FIFO: begin
                    sda_dir      <= 1'b0;      // Release SDA
                    data_to_fifo <= shift_reg; // Send parallel byte to FIFO
                    write_en     <= 1'b1;      // Pulse write enable
                    state        <= IDLE;
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
