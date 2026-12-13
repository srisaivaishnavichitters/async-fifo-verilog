# Parameterized Asynchronous FIFO (Verilog)

A synthesizable, dual-clock FIFO for safely transferring data between independent write and read clock domains. This project includes Gray-coded pointers, two-stage clock-domain synchronizers, full/empty protection, a self-checking simulation testbench, and a GitHub Actions simulation workflow.

## Features

- Independent `write_clk` and `read_clk` domains.
- Configurable data width and power-of-two FIFO depth.
- Binary pointers for memory addressing and Gray-coded pointers for CDC.
- Two-flop synchronizers for each Gray-coded pointer, marked with `ASYNC_REG` attributes.
- Correct full detection by inverting the two most significant bits of the synchronized read Gray pointer; empty detection compares the next read Gray pointer with the synchronized write pointer.
- Asynchronous reset assertion with reset deassertion synchronized separately to each clock domain.
- Self-checking testbench exercises reset, full/empty behavior, blocked writes, FIFO ordering, wraparound, and concurrent traffic with unrelated clocks.

## Repository layout

```text
rtl/async_fifo.v          FIFO RTL
 tb/async_fifo_tb.sv       Self-checking testbench
Makefile                  Icarus Verilog simulation targets
.github/workflows/ci.yml  Simulation on pushes and pull requests
```

## Interface

| Signal | Direction | Description |
| --- | --- | --- |
| `write_clk` | input | Write-side clock. |
| `read_clk` | input | Read-side clock; independent of `write_clk`. |
| `rst_n` | input | Shared active-low asynchronous reset. Deassertion is synchronized in each clock domain. |
| `write_en` | input | Request a write on a rising `write_clk` edge. Ignored while `full` is high. |
| `data_in` | input | Data sampled for an accepted write. |
| `read_en` | input | Request a read on a rising `read_clk` edge. Ignored while `empty` is high. |
| `data_out` | output | Asynchronous view of the current read address. Undefined when empty. |
| `full` | output | Write-domain status; deassertion can lag a read because of CDC synchronization. |
| `empty` | output | Read-domain status; deassertion can lag a write because of CDC synchronization. |

A write is accepted when `write_en && !full` is true at a rising write-clock edge. A read is accepted when `read_en && !empty` is true at a rising read-clock edge. The FIFO does not provide separate overflow/underflow error outputs; requests made while blocked do not advance the corresponding pointer.

## Parameters

| Parameter | Default | Description |
| --- | ---: | --- |
| `DATA_WIDTH` | 8 | Number of bits in each FIFO word. |
| `ADDR_WIDTH` | 4 | Address width. FIFO capacity is `2**ADDR_WIDTH` words. Must be at least 1. |

The extra pointer bit distinguishes wraparound and supports full detection. The memory is not reset; pointers and status flags are reset, and memory contents must be treated as invalid until written.

## Run the simulation

Install [Icarus Verilog](https://iverilog.fandom.com/wiki/Installation_Guide) and GNU Make, then run:

```sh
make test
```

To remove generated simulation output:

```sh
make clean
```

The testbench uses 10 ns and 14 ns clock periods and exits with a non-zero status on a mismatch or timeout. GitHub Actions runs the same test on pushes and pull requests.

## Example instantiation

```verilog
async_fifo #(
    .DATA_WIDTH(32),
    .ADDR_WIDTH(5)  // 32 words
) data_fifo (
    .write_clk (clk_a),
    .read_clk  (clk_b),
    .rst_n     (reset_n),
    .write_en  (push),
    .data_in   (write_data),
    .read_en   (pop),
    .data_out  (read_data),
    .full      (fifo_full),
    .empty     (fifo_empty)
);
```

Drive `write_en` and `data_in` in the write-clock domain, and `read_en` in the read-clock domain. Treat each status flag as local to its associated clock domain; do not use `full` as a read-domain status or `empty` as a write-domain status without synchronizing it.

## Synthesis and physical integration

The RTL is technology-independent and does not include board-specific pin constraints. The FIFO is a reusable module, not a top-level FPGA design. To connect it to physical board pins, instantiate it from a top-level module, connect that wrapper's ports to the board signals, then add the correct pin assignments and clock constraints for the target FPGA and board. Pin names and constraint syntax are vendor/board-specific; no pin map is supplied because no target board was specified.

The memory uses a combinational read (`data_out` follows the current read address), which is suitable for FPGA distributed RAM or register-based implementations. Some block RAMs require synchronous reads; for those targets, adapt the read interface and validate the resulting latency against the system requirements. Apply the vendor's recommended CDC constraints and verify the two-stage synchronizers are recognized by timing/CDC analysis. The `ASYNC_REG` attributes are hints and do not replace device-specific CDC constraints or review.

## Design notes

- Use a common reset source for both domains. Reset should be asserted long enough to reach both domains; deassertion is released synchronously to each clock.
- The full and empty flags are conservative because pointers cross domains through two synchronizer stages. A remote read/write may take multiple local clock cycles to be reflected in the opposite flag.
- Do not compare binary pointers across clock domains. Only Gray-coded pointers are synchronized.
- This implementation assumes a power-of-two depth, as required by the binary/Gray pointer scheme.

## License

No license has been selected for this repository. Add a license before redistributing or reusing the project.