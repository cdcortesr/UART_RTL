`timescale 1ns / 1ps

module axi_fifo_reset_tb;
    reg clk = 0;
    reg resetn = 0;
    reg [5:0] awaddr = 0, araddr = 0;
    reg awvalid = 0, wvalid = 0, bready = 0, arvalid = 0, rready = 0;
    reg [31:0] wdata = 0;
    reg [3:0] wstrb = 0;
    reg tx_ready = 0;
    wire awready, wready, bvalid, arready, rvalid;
    wire [1:0] bresp, rresp;
    wire [31:0] rdata;
    wire tx_valid, rx_ready;
    wire [7:0] tx_data;

    always #5 clk = ~clk;

    axi_fifo dut (
        .s_axi_aclk(clk), .s_axi_aresetn(resetn),
        .s_axi_awaddr(awaddr), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
        .s_axi_wdata(wdata), .s_axi_wstrb(wstrb), .s_axi_wvalid(wvalid),
        .s_axi_wready(wready), .s_axi_bready(bready), .s_axi_bvalid(bvalid),
        .s_axi_bresp(bresp), .s_axi_araddr(araddr), .s_axi_arvalid(arvalid),
        .s_axi_arready(arready), .s_axi_rready(rready), .s_axi_rvalid(rvalid),
        .s_axi_rdata(rdata), .s_axi_rresp(rresp),
        .tx_clk(1'b1), .rx_clk(1'b0), .tx_ready(tx_ready),
        .tx_valid(tx_valid), .tx_data(tx_data), .rx_data(8'b0),
        .frame_err_p(1'b0), .parity_err_p(1'b0), .rx_valid(1'b0),
        .rx_ready(rx_ready)
    );

    task read_and_check;
        input [5:0] address;
        input [1:0] response;
        begin
            @(negedge clk);
            araddr = address;
            arvalid = 1;
            do @(posedge clk); while (!arready);
            @(negedge clk);
            arvalid = 0;
            wait (rvalid);
            #1;
            if (rresp !== response || rdata !== 0)
                $fatal(1, "unexpected read response: address=%h resp=%b data=%h",
                       address, rresp, rdata);
            repeat (2) @(negedge clk);
            if (!rvalid || rresp !== response)
                $fatal(1, "read response changed under backpressure");
            rready = 1;
            @(negedge clk);
            rready = 0;
        end
    endtask

    task send_write;
        input [31:0] value;
        input [3:0] strobe;
        begin
            @(negedge clk);
            awaddr = 0;
            awvalid = 1;
            do @(posedge clk); while (!awready);
            @(negedge clk);
            awvalid = 0;
            repeat (2) @(negedge clk);
            wdata = value;
            wstrb = strobe;
            wvalid = 1;
            do @(posedge clk); while (!wready);
            @(negedge clk);
            wvalid = 0;
            wait (bvalid);
            if (bresp !== 2'b00)
                $fatal(1, "write response was not OKAY");
        end
    endtask

    task consume_tx;
        input [7:0] value;
        begin
            wait (tx_valid);
            #1;
            if (tx_data !== value)
                $fatal(1, "unexpected TX byte %h, expected %h", tx_data, value);
            @(negedge clk);
            tx_ready = 1;
            @(negedge clk);
            tx_ready = 0;
        end
    endtask

    initial begin
        #1;
        resetn = 1;
        #1;
        resetn = 0;
        #1;
        if (rvalid !== 0 || arready !== 1)
            $fatal(1, "read channel was not reset");
        repeat (2) @(negedge clk);
        resetn = 1;

        read_and_check(6'h04, 2'b10);
        read_and_check(6'h3c, 2'b11);

        send_write(32'h000000a5, 4'b0001);
        consume_tx(8'ha5);
        @(negedge clk);
        bready = 1;
        @(negedge clk);
        bready = 0;
        send_write(32'h44332211, 4'b0101);
        consume_tx(8'h11);
        consume_tx(8'h33);
        @(negedge clk);
        bready = 1;
        @(negedge clk);
        bready = 0;
        send_write(32'h44332211, 4'b1111);
        consume_tx(8'h11);
        consume_tx(8'h22);
        consume_tx(8'h33);
        consume_tx(8'h44);
        @(negedge clk);
        resetn = 0;
        #1;
        if (bvalid !== 0 || rvalid !== 0 || arready !== 1)
            $fatal(1, "reset did not clear pending responses");
        $display("axi_fifo_reset_tb passed");
        $finish;
    end

    initial begin
        #100000;
        $fatal(1, "test timed out");
    end
endmodule
