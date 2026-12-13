IVERILOG ?= iverilog
VVP ?= vvp
BUILD_DIR ?= build

.PHONY: all test clean

all: test

test: $(BUILD_DIR)/async_fifo_tb
	$(VVP) $<

$(BUILD_DIR)/async_fifo_tb: rtl/async_fifo.v tb/async_fifo_tb.sv
	mkdir -p $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s async_fifo_tb -o $@ $^

clean:
	rm -rf $(BUILD_DIR)
