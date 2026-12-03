# CEG 3155 Project: UART Design (Debuggable Traffic Light Controller)

This repository contains a complete UART in **structural VHDL** for the Nexys A7-100T. It is connected to the Lab 3 traffic light controller. Each time the 4-state FSM changes state, a debug message is sent to the PC over the USB-UART.

| State | Lights | Message sent |
|---|---|---|
| A (00) | main green / side red  | `Mg_Sr` + CR |
| C (01) | main yellow / side red | `My_Sr` + CR |
| D (11) | main red / side green  | `Mr_Sg` + CR |
| E (10) | main red / side yellow | `Mr_Sy` + CR |

* **Interrupt mode:** the UART FSM (the simulated microcontroller) only accesses the UART after `IRQ` goes high. This uses `TIE`/`RIE` in SCCR, with `IRQ = TIE·TDRE + RIE·(RDRF + OE)`.
* **Receiving:** any key typed in the terminal raises a receive interrupt. The FSM reads `RDR` and toggles the case of the messages (`Mg_Sr` → `mG_sR`). The current message is re-sent at once so the change is visible. Typing another key switches back.
* **Bonus display:** the running counter (green counter in A/D, yellow timer in C/E) is shown in decimal on the 7-segment display. AN0 is the ones digit and AN4 is the tens digit. The display is refreshed at about 763 Hz (bit 16 of a free-running counter).

---

## One-click demo (Windows, no Vivado GUI)

Double-click **`demo.bat`** (or run `demo.bat COM6` in a terminal). It does three things:
1. **Builds** `bitstream\top_level.bit` with Vivado in batch mode, but only if the file doesn't exist yet. The first build takes about 5–10 minutes.
2. **Programs** the board over USB-JTAG.
3. **Opens PuTTY** on COM6 at 38400 8N1, with CR treated as a new line.

Then press **CPU_RESET** on the board.

| Script | What it does |
|---|---|
| `build.bat` | builds the bitstream only. The log is `bitstream\build.log` |
| `program.bat` | programs the board with the existing bitstream |
| `terminal.bat [COMx]` | opens PuTTY with the right settings (default COM6) |

Vivado is found through your PATH or under `C:\Xilinx\Vivado\<version>`. If it isn't found, set it before running:

```bash
set VIVADO=C:\Xilinx\Vivado\2022.1\bin\vivado.bat
```

The build uses Vivado's non-project flow (`scripts/build_bitstream.tcl`), so it can't get stuck in the GUI's "Queued" run state.

## Demo guide

### 1. Build the bitstream
**Option A: script (recommended).** From the repository root:
```bash
vivado -mode batch -source scripts/build_vivado.tcl
```
This writes the bitstream to `vivado/uart_tlc.runs/impl_1/top_level.bit`.

**Option B: Vivado GUI.**
1. Create a new RTL project for part `xc7a100tcsg324-1`.
2. Add every file in `src/` as a design source and `constraints/pin_map.xdc` as the constraint file.
3. Set `top_level` as the top module.
4. Run Synthesis, then Implementation, then Generate Bitstream.

### 2. Program the board
Open the Hardware Manager, choose Auto Connect, then Program Device with `top_level.bit`.

### 3. Open the serial terminal
Open PuTTY or Tera Term on the board's COM port at **38400 baud, 8 data bits, no parity, 1 stop bit, flow control None**.

> Each message ends with a carriage return (CR) only. To get one message per line:
> * **PuTTY:** Terminal → enable *"Implicit LF in every CR"*.
> * **Tera Term:** Setup → Terminal → New-line *Receive* = **AUTO** (or CR+LF).
>
> Without this setting, every message overwrites the same line.

### 4. Board controls
| Control | Function |
|---|---|
| `SW[3:0]` (SW1) | green time. A value N lasts N+1 seconds. Suggested: `0011` (4 s) |
| `SW[7:4]` (SW2) | yellow time. A value N lasts N+1 seconds. Suggested: `0010` (3 s) |
| `BTNC` | car on the side street. **Hold for about 1 s**, because the FSM samples it on the 1 Hz tick |
| `CPU_RESET` | global reset |
| LED16 (RGB) | main street light: red / green, blue = yellow |
| LED17 (RGB) | side street light: red / green, blue = yellow |
| AN4 AN0 | counter value, 00–15 |

### 5. Demo script
1. Press **CPU_RESET**. The terminal prints `Mg_Sr`, LED16 is green, LED17 is red, and the display counts 00, 01, … up to SW1, then holds.
2. Hold **BTNC** for about 1 s. The terminal prints `My_Sr`, `Mr_Sg`, `Mr_Sy` and `Mg_Sr`, one message per state change. The LEDs and the display counter follow.
3. **Type any key** in the terminal. `mG_sR` is printed straight away, and later messages stay inverted (`mY_sR`, …).
4. Type a key again. The messages return to normal case.
5. Change SW1 or SW2 and show that the green and yellow times change.

---

## Simulation

**Vivado XSim (one click):** double-click **`xsim.bat`**, or run `xsim.bat tb_uart`. It uses the Vivado installation that `demo.bat` already found, compiles everything, runs the testbench and opens the waveform viewer.

**ModelSim / Questa (one click):** double-click **`modelsim.bat`**, or run `modelsim.bat tb_uart` for a specific testbench. The script compiles everything, runs the testbench and opens the waveforms. `tb_system` simulates 58 ms, so it can take a few minutes. Each testbench prints PASSED or FAILED in the transcript.


All testbenches are self-checking: each one prints `PASSED` or `FAILED`.

**GHDL**
```bash
sim/run_all.sh
```
```bash
bash sim/run_display.sh
```
To also write VCD waveforms to `sim/build/` for GTKWave, run `VCD=1 sim/run_all.sh`.

**Vivado XSim:** the build script also adds the testbenches. `tb_system` is the simulation top, and its runtime is already set to 60 ms.

| Testbench | What it checks | Result |
|---|---|---|
| `tb_char_rom` | all 48 message characters (4 states × 6 chars × normal/inverted) | PASSED |
| `tb_baud_gen` | all 8 baud rates of Table 2 (bit period = 16 × DIV clocks) | PASSED |
| `tb_uart` | reset values, 38400 and 19200 baud bit timing, frame format, TX→RX loopback, double buffering, overrun (OE), framing error (FE), false-start rejection, TIE/RIE interrupts, SCCR read-back | PASSED (28 checks) |
| `tb_seg_display` | `seg7_dec`, `bin2bcd4`, digit multiplexing on AN0/AN4 for values 0–15 | PASSED |
| `tb_system` | the whole system: a terminal model decodes TxD and checks all 11 expected messages (two full light cycles, two typed keys, inversion and re-send), and checks the display counter every second | PASSED |

In `tb_system`, one simulated "second" is shortened to 2 ms (`DIV_1HZ = 200000`). This lets each 6-byte message (1.56 ms at 38400 baud) fit inside one second.

---

## Source files (`src/`)

| File | Block |
|---|---|
| `top_level.vhd` | board pin names (Table 5) → `debuggable_tlc`, wiring only |
| `debuggable_tlc.vhd` | Figure 7 entity. Inverts `CPU_RESETN` once to make the single active-high reset |
| `traffic_light.vhd`, `fsm_controller.vhd`, `debouncer.vhd`, `clk_div.vhd` | Lab 3 traffic light: 4-state FSM, counters, comparators |
| `uart_fsm.vhd`, `char_rom.vhd` | UART FSM (simulated microcontroller, interrupt mode) and the message ROM |
| `uart.vhd` | UART top level: SCCR, SCSR, read multiplexer |
| `uart_tx.vhd`, `uart_rx.vhd`, `baud_gen.vhd` | transmitter (TDR/TSR), receiver (RSR/RDR, 8× oversampling), baud generator (Table 2 divisors) |
| `addr_decoder.vhd`, `irq_gen.vhd` | address decoder (Table 3) and interrupt generator |
| `seg_display.vhd`, `bin2bcd4.vhd`, `seg7_dec.vhd` | bonus 7-segment display |
| `gates.vhd`, `dff_en.vhd`, `dff_en_p.vhd`, `half_adder.vhd`, `mux*.vhd`, `comp*.vhd`, `counter*.vhd`, `regN.vhd` | atomic and small structural modules |
| `components.vhd` | component declarations (compile first) |

## Design notes
* **Modelling style:** Section 8 of the handout says *"Behavioral level of modeling will not be accepted"*. So every block is structural: gates, D flip-flops, and modules built from them. The only behavioural block is the clock divider, which the handout allows. The code also analyses as VHDL-93, which is Vivado's default.
* **One clock, one reset:** everything runs on the 100 MHz clock. Slower rates (1 Hz, 100 Hz, BClkx8, BClk) are one-cycle clock-enable strobes, not derived clocks. No PLL, MMCM or IP is used.
* **Data bus:** the tri-state data bus is split into `din` (CPU→UART) and `dout` (UART→CPU), because the FPGA fabric has no internal tri-states. Table 3's "Z" row becomes `dout = 0x00`.
* **Switches (Table 4/5):** SW1 is the green time for both streets and SW2 is the yellow time for both. Both use a `>=` comparison, so lowering a switch while a counter is running still ends the state.
* **Status flags:** OE and FE are cleared by reading SCSR. RDRF is cleared by reading RDR. TDRE is cleared by writing TDR.
* **Reused code:** the Lab 3 blocks come from the group's own repository, `kev-wo/Sequential-Machine-Traffic-Light-Controller`. Their reset was changed to active-high.
