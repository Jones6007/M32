`default_nettype none

module m32_spi_flash_model #(
    parameter integer FLASH_BYTES = 1048576,
    parameter [1023:0] HEX_FILE = ""
) (
    input  wire       spi_cs_no,
    input  wire       spi_sck_o,
    input  wire [3:0] spi_dq_o,
    input  wire [3:0] spi_dq_oe,
    output wire [3:0] spi_dq_i
);
    localparam [2:0] ST_CMD   = 3'd0;
    localparam [2:0] ST_ADDR  = 3'd1;
    localparam [2:0] ST_DUMMY = 3'd2;
    localparam [2:0] ST_DATA  = 3'd3;
    localparam [2:0] ST_IDLE  = 3'd4;

    reg [7:0] mem [0:FLASH_BYTES-1];
    reg [1023:0] hex_path;
    reg [2:0] state;
    reg [7:0] cmd_shift;
    reg [23:0] addr_shift;
    reg [23:0] byte_addr;
    reg [7:0] data_byte;
    reg [1:0] read_width;
    reg [2:0] bit_count;
    reg [4:0] addr_bit_count;
    reg [2:0] dummy_bit_count;
    reg [2:0] data_bit;
    reg [3:0] dq_q;
    reg sck_last;
    reg hold_first_data_fall;
    integer trace_spi;
    integer idx;
    integer load_fd;
    integer load_rc;
    integer load_idx;
    reg [7:0] load_byte;

    assign spi_dq_i = dq_q;

    /* verilator lint_off UNUSEDSIGNAL */
    wire [3:0] unused_spi_dq_oe = spi_dq_oe;
    /* verilator lint_on UNUSEDSIGNAL */

    function [7:0] flash_byte;
        input [23:0] addr;
        begin
            if ({8'b0, addr} < FLASH_BYTES) begin
                flash_byte = mem[addr[19:0]];
            end else begin
                flash_byte = 8'hff;
            end
        end
    endfunction

    function [3:0] data_lanes;
        input [7:0] data;
        input [2:0] bit_pos;
        input [1:0] width;
        begin
            case (width)
                2'd1: data_lanes = {2'b11, data[bit_pos], data[bit_pos - 3'd1]};
                2'd2: data_lanes = {
                    data[bit_pos],
                    data[bit_pos - 3'd1],
                    data[bit_pos - 3'd2],
                    data[bit_pos - 3'd3]
                };
                default: data_lanes = {2'b11, data[bit_pos], 1'b1};
            endcase
        end
    endfunction

    initial begin
        for (idx = 0; idx < FLASH_BYTES; idx = idx + 1) begin
            mem[idx] = 8'hff;
        end
        hex_path = HEX_FILE;
        if (!$value$plusargs("flash_hex=%s", hex_path)) begin
            hex_path = HEX_FILE;
        end
        trace_spi = 0;
        if (!$value$plusargs("trace_spi=%d", trace_spi)) begin
            trace_spi = 0;
        end
        if (hex_path != "") begin
            load_fd = $fopen(hex_path, "r");
            if (load_fd == 0) begin
                $display("FAIL: cannot open SPI flash hex %0s", hex_path);
                $fatal(1);
            end
            load_idx = 0;
            while (!$feof(load_fd) && (load_idx < FLASH_BYTES)) begin
                load_rc = $fscanf(load_fd, "%h\n", load_byte);
                if (load_rc == 1) begin
                    mem[load_idx] = load_byte;
                    load_idx = load_idx + 1;
                end
            end
            $fclose(load_fd);
            if (trace_spi != 0) begin
                $display("SPI_FLASH: loaded %0s first=%02x %02x %02x %02x",
                         hex_path, mem[0], mem[1], mem[2], mem[3]);
            end
        end
        state = ST_IDLE;
        cmd_shift = 8'b0;
        addr_shift = 24'b0;
        byte_addr = 24'b0;
        data_byte = 8'hff;
        read_width = 2'd0;
        bit_count = 3'b0;
        addr_bit_count = 5'b0;
        dummy_bit_count = 3'b0;
        data_bit = 3'd7;
        dq_q = 4'hf;
        sck_last = 1'b0;
        hold_first_data_fall = 1'b0;
    end

    always @(spi_cs_no or spi_sck_o) begin
        if (spi_cs_no) begin
            state = ST_IDLE;
            cmd_shift = 8'b0;
            addr_shift = 24'b0;
            byte_addr = 24'b0;
            data_byte = 8'hff;
            read_width = 2'd0;
            bit_count = 3'b0;
            addr_bit_count = 5'b0;
            dummy_bit_count = 3'b0;
            data_bit = 3'd7;
            dq_q = 4'hf;
            sck_last = spi_sck_o;
            hold_first_data_fall = 1'b0;
        end else begin
            if (sck_last && !spi_sck_o) begin
                if (state == ST_DATA) begin
                    if (hold_first_data_fall) begin
                        hold_first_data_fall = 1'b0;
                    end else if (((read_width == 2'd0) && (data_bit == 3'd0)) ||
                                 ((read_width == 2'd1) && (data_bit <= 3'd1)) ||
                                 ((read_width == 2'd2) && (data_bit <= 3'd3))) begin
                        byte_addr = byte_addr + 24'd1;
                        data_byte = flash_byte(byte_addr);
                        data_bit = 3'd7;
                        dq_q = data_lanes(data_byte, 3'd7, read_width);
                    end else begin
                        case (read_width)
                            2'd1: data_bit = data_bit - 3'd2;
                            2'd2: data_bit = data_bit - 3'd4;
                            default: data_bit = data_bit - 3'd1;
                        endcase
                        dq_q = data_lanes(data_byte, data_bit, read_width);
                    end
                end
            end else if (!sck_last && spi_sck_o) begin
                case (state)
                    ST_IDLE: begin
                        state = ST_CMD;
                        cmd_shift = {7'b0, spi_dq_o[0]};
                        bit_count = 3'd1;
                    end
                    ST_CMD: begin
                        cmd_shift = {cmd_shift[6:0], spi_dq_o[0]};
                        if (bit_count == 3'd7) begin
                            if (trace_spi != 0) begin
                                $display("SPI_FLASH: cmd 0x%02x", cmd_shift);
                            end
                            if ((cmd_shift == 8'h03) || (cmd_shift == 8'h3b) || (cmd_shift == 8'h6b)) begin
                                if (trace_spi != 0) begin
                                    $display("SPI_FLASH: cmd accepted");
                                end
                                case (cmd_shift)
                                    8'h3b: read_width = 2'd1;
                                    8'h6b: read_width = 2'd2;
                                    default: read_width = 2'd0;
                                endcase
                                state = ST_ADDR;
                                addr_shift = 24'b0;
                                addr_bit_count = 5'b0;
                            end else begin
                                state = ST_IDLE;
                            end
                            bit_count = 3'b0;
                        end else begin
                            bit_count = bit_count + 3'd1;
                        end
                    end
                    ST_ADDR: begin
                        addr_shift = {addr_shift[22:0], spi_dq_o[0]};
                        if (addr_bit_count == 5'd23) begin
                            byte_addr = addr_shift;
                            data_byte = flash_byte(addr_shift);
                            data_bit = 3'd7;
                            dq_q = data_lanes(data_byte, 3'd7, read_width);
                            if (trace_spi != 0) begin
                                $display("SPI_FLASH: addr 0x%06x byte0=0x%02x",
                                         addr_shift, flash_byte(addr_shift));
                            end
                            if (read_width == 2'd0) begin
                                hold_first_data_fall = 1'b1;
                                state = ST_DATA;
                            end else begin
                                dq_q = 4'hf;
                                dummy_bit_count = 3'b0;
                                state = ST_DUMMY;
                            end
                        end else begin
                            addr_bit_count = addr_bit_count + 5'd1;
                        end
                    end
                    ST_DUMMY: begin
                        if (dummy_bit_count == 3'd7) begin
                            data_bit = 3'd7;
                            dq_q = data_lanes(data_byte, 3'd7, read_width);
                            hold_first_data_fall = 1'b1;
                            state = ST_DATA;
                        end else begin
                            dummy_bit_count = dummy_bit_count + 3'd1;
                        end
                    end
                    default: begin
                    end
                endcase
            end
            sck_last = spi_sck_o;
        end
    end
endmodule

`default_nettype wire
