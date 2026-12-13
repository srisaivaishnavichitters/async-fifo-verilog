# Parameterized Asynchronous FIFO (Verilog)

A synthesizable, dual-clock FIFO for transferring data between independent write and read clock domains. This repository contains the RTL, a self-checking testbench, waveform output, a Makefile, continuous integration, and this setup guide.

## Project contents

```text
rtl/async_fifo.v         Parameterized synthesizable FIFO
 tb/async_fifo_tb.sv      Self-checking SystemVerilog testbench
Makefile                 Build and simulation commands
.github/workflows/ci.yml Automated simulation on pushes and pull requests
```

The extra leading space on the testbench path is for readability only; the actual path is `tb/async_fifo_tb.sv`.

## Tools used

- **Verilog-2001** for the synthesizable FIFO module.
- **SystemVerilog** for the testbench (compiled with Icarus Verilog's `-g2012` option).
- **Icarus Verilog (`iverilog` and `vvp`)** to compile and run simulation.
- **GNU Make** to provide repeatable `make test` and `make clean` commands.
- **Git and GitHub** for version control and hosting; GitHub Actions runs the simulation in CI.
- **GTKWave (optional)** to inspect the generated VCD waveform.
- No FPGA board, vendor synthesis tool, or physical pin map is required to run the simulation. Pin constraints depend on the target board and are not included.

## Start from a new computer

### 1. Install the tools

Choose the instructions for your operating system.

**Ubuntu or Debian Linux**

```sh
sudo apt update
sudo apt install -y git make iverilog
```

**macOS with Homebrew**

```sh
brew install git make icarus-verilog
```

**Windows**

The simplest route is WSL 2 with Ubuntu. In an Administrator PowerShell terminal, install WSL if it is not already installed:

```powershell
wsl --install -d Ubuntu
```

Open the Ubuntu terminal, then install the Linux tools:

```sh
sudo apt update
sudo apt install -y git make iverilog
```

If you prefer a graphical waveform viewer, install GTKWave too (`sudo apt install -y gtkwave` on Ubuntu/Debian; `brew install --cask gtkwave` on macOS, if available for your Homebrew setup).

### 2. Get the project source

This repository is private by default. To clone it, install GitHub CLI (`gh`), authenticate with an account that can access the repository, and run:

```sh
gh auth login
gh repo clone srisaivaishnavichitters/async-fifo-verilog
cd async-fifo-verilog
```

Alternatively, download the repository ZIP from its GitHub page and extract it. If the owner changes the repository visibility to public, it can also be cloned with `git clone https://github.com/srisaivaishnavichitters/async-fifo-verilog.git`.

### 3. Run the testbench

From the repository root:

```sh
make test
```

Expected final output:

```text
PASS: asynchronous FIFO directed, full/empty, and concurrent tests
```

A mismatch or simulation timeout makes the test fail with a non-zero exit status. The command compiles the RTL and testbench using Icarus Verilog, then runs the simulation using `vvp`.

The equivalent commands without Make are:

```sh
mkdir -p build
iverilog -g2012 -Wall -s async_fifo_tb -o build/async_fifo_tb rtl/async_fifo.v tb/async_fifo_tb.sv
vvp build/async_fifo_tb
```

The test writes `build/async_fifo.vcd`. Open it with GTKWave to inspect clocks, reset, enables, data, pointers, and status signals:

```sh
gtkwave build/async_fifo.vcd
```

Generated files are ignored by Git. Remove the simulation executable and waveform with:

```sh
make clean
```

## How to work on the design

1. Edit the synthesizable module in `rtl/async_fifo.v`.
2. Add or adjust checks in `tb/async_fifo_tb.sv` for the behavior you change.
3. Run `make test` and inspect the VCD in GTKWave if you need to debug timing.
4. Commit and push your changes. The GitHub Actions workflow runs the same self-checking simulation for pushes and pull requests.

For example, the testbench uses an 8-bit data width and an 8-word FIFO. Change `DATA_WIDTH`, `ADDR_WIDTH`, or test scenarios in the testbench to explore other supported configurations. The RTL defaults to an 8-bit data width and `ADDR_WIDTH=4` (16 entries).

## FIFO design

- Independent `write_clk` and `read_clk` domains.
- Binary pointers address the memory; Gray-coded pointers cross clock domains.
- Two-flop synchronizers transfer each Gray-coded pointer to the opposite domain and carry `ASYNC_REG` attributes.
- Full detection compares the next write Gray pointer with the synchronized read Gray pointer after inverting its two most significant bits. Empty detection compares the next read Gray pointer with the synchronized write Gray pointer.
- Reset asserts asynchronously and deasserts synchronously in each clock domain.
- The FIFO ignores writes while full and reads while empty; it has no separate overflow/underflow outputs.

### Interface

| Signal | Direction | Description |
| --- | --- | --- |
| `write_clk` | input | Write-side clock. |
| `read_clk` | input | Independent read-side clock. |
| `rst_n` | input | Shared active-low asynchronous reset. Deassertion is synchronized per clock domain. |
| `write_en` | input | Request a write on a rising `write_clk` edge; ignored while full. |
| `data_in` | input | Data sampled for an accepted write. |
| `read_en` | input | Request a read on a rising `read_clk` edge; ignored while empty. |
| `data_out` | output | Asynchronous view of the current read address; undefined when empty. |
| `full` | output | Write-domain status. It may take multiple write clocks to reflect a read in the other domain. |
| `empty` | output | Read-domain status. It may take multiple read clocks to reflect a write in the other domain. |

### Parameters

| Parameter | Default | Description |
| --- | ---: | --- |
| `DATA_WIDTH` | 8 | Bits per FIFO word. |
| `ADDR_WIDTH` | 4 | Address width; FIFO depth is `2**ADDR_WIDTH`. Must be at least 1. |

The memory is not reset; treat contents as invalid until written. Depth must be a power of two. Each status flag belongs to its own clock domain: do not use `full` as a read-domain flag or `empty` as a write-domain flag without synchronizing it.

### Example instantiation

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

## Synthesis and FPGA pin integration

The FIFO is a reusable module, not a complete FPGA top-level design. To connect it to physical board pins, create a top-level wrapper that instantiates the FIFO, connect the wrapper's ports to board-level signals, and add the correct pin assignments and clock constraints for the target FPGA board. Pin names and constraint syntax are vendor- and board-specific, so no pin file is included without a board model. Apply the FPGA vendor's CDC guidance and confirm the synchronizers are recognized by timing/CDC analysis.

The memory has a combinational read, suitable for distributed RAM or registers. Some FPGA block RAMs require synchronous reads; adapt the read interface and validate the latency if targeting such memory.

## License

No license has been selected for this repository. Add a license before redistributing or reusing the project.
