module rgb_mem_small (
	input wire video_on,
	input wire [9:0] x,
	input wire [9:0] y,
	output reg [3:0] red,
	output reg [3:0] green,
	output reg [3:0] blue
);
	parameter WIDTH = 8;
	parameter HEIGHT = 8;

	reg [7:0] mem_r [0:WIDTH*HEIGHT-1];
	reg [7:0] mem_g [0:WIDTH*HEIGHT-1];
	reg [7:0] mem_b [0:WIDTH*HEIGHT-1];

	integer i;
	integer fd;
	integer r, g, b;
	integer code;

	initial begin
		fd = $fopen("shailesh/photo1_small.txt", "r");
		if (fd == 0) begin
			$display("ERROR: could not open photo1_data.txt");
		end else begin
			for (i = 0; i < WIDTH*HEIGHT; i = i + 1) begin
				code = $fscanf(fd, "%d %d %d", r, g, b);
				mem_r[i] = r;
				mem_g[i] = g;
				mem_b[i] = b;
			end
			$fclose(fd);
			$display("Image loaded: %0d pixels", WIDTH*HEIGHT);
		end
	end

	wire [16:0] addr = y * WIDTH + x;

	always @(*) begin
		if (video_on) begin
			red = mem_r[addr][7:4];
			green = mem_g[addr][7:4];
			blue = mem_b[addr][7:4];
		end else begin
			red = 0; green = 0; blue = 0;
		end
	end
endmodule
