# UART in VHDL: baud-rate generator, transmitter and receiver

A UART (8 data bits, even parity, 1 stop bit, **8E1**) written in VHDL for a 100 MHz FPGA clock.
It was my part of a team project at CPE Lyon (February–March 2026): a real-time clock (RTC) whose registers
can be read and written from a PC over UART. This repository contains only the UART modules I wrote.

## Modules

| File | What it does |
|---|---|
| `rtl/baudrate_generator.vhd` | Produces one tick at 16 × the baud rate; 4 selectable baud rates |
| `rtl/tx.vhd` | Transmitter FSM: Idle → Start → Data (8 bits, LSB first) → Parity → Stop |
| `rtl/rx.vhd` | Receiver FSM: detects the start bit, samples each bit in its middle, checks parity and stop bit |
| `rtl/rising_edge_detector.vhd`, `rtl/dff.vhd` | Helpers used by the receiver |
| `rtl/clock_divider.vhd`, `rtl/mux2_2x16bit.vhd` | Divider and divisor table used by the baud-rate generator (see Credits) |
| `tb/uart_loopback_tb.vhd` | Self-checking testbench: baud-rate generator → TX → RX |

```
             sel (2 bits)
                 |
 clk 100 MHz ->[ baudrate_generator ]-- tick (16 x baud) --+---------------+
                                                           |               |
 d_in, tx_start ------------------------------------->[  tx  ]-- line -->[  rx  ]--> data, rx_done, rx_error
```

## Baud rates

The divider counts from 0 to DIV, so it gives one tick every DIV + 1 clocks: DIV = 100 MHz / (baud × 16) − 1.

| `sel` | Baud rate | DIV | Real baud rate | Error |
|---|---|---|---|---|
| `00` | 115200 | 53 | 115 741 | +0.47 % |
| `01` | 19200 | 325 | 19 172 | −0.15 % |
| `11` | 9600 | 650 | 9 601 | +0.01 % |
| `10` | 4800 | 1301 | 4 800 | +0.01 % |

When `sel` changes, the divider is reset for one clock, so its counter never has to run past a new, smaller DIV.

## How it works

- **TX** counts 16 ticks per bit. Parity is computed when the byte is loaded, before it is shifted out.
- **RX** passes the line through a 2-flip-flop synchronizer, waits 8 ticks after the falling edge to reach
  the middle of the start bit, then samples every 16 ticks. If the line goes back to `1` during the start
  bit, it is treated as noise. A parity mismatch raises `rx_error`; a frame is reported with `rx_done`
  only if both parity and stop bit are correct. `rx_done` and `rx_error` are one-clock pulses.

## Simulation

In Vivado: add `rtl/*.vhd` as design sources and `tb/uart_loopback_tb.vhd` as a simulation source,
set `uart_loopback_tb` as the simulation top, run behavioral simulation and type `run all` in the Tcl console.
The testbench checks:

1. 6 bytes (`55 A5 00 FF 3C 01`) sent from TX to RX arrive unchanged, with `rx_done` and without `rx_error`;
2. one bit on the line lasts exactly 16 ticks (864 clocks at 115200 baud);
3. a frame with a wrong parity bit raises `rx_error` and not `rx_done`.

It prints `TEST PASSED` at the end, or stops at the first failed check.
Last run: Vivado XSim 2025.2, all three checks pass (`TEST PASSED` at 890.6 µs).

## Changes from the first version

A later review of the first version found and fixed these problems:

- **TX speed:** TX moved to the next bit on every oversampling tick, so it sent 16 times too fast. It now counts 16 ticks per bit.
- **Parity:** TX computed the parity on the shifted register (only the last bit was left in it) and both TX and RX used odd parity while calling it even. Both now use even parity on the full byte.
- **RX registers:** the shift register, the output data and the flags were assigned in the combinational process, which creates latches. They are now registers, and the sensitivity list is complete.
- **RX input:** added a 2-flip-flop synchronizer on `rx`, which comes from outside the FPGA.
- **Divider reset:** the reset on a baud-rate change came from combinational logic and could glitch; it is now registered.
- **Divisor values:** each was 1 too high (the counter includes 0), giving −1.36 % at 115200 baud; now +0.47 %.

## Credits

Team project at CPE Lyon. I wrote the baud-rate generator, the transmitter and the receiver.
`clock_divider.vhd` and `mux2_2x16bit.vhd` come from earlier students' work, with their authors in the file headers;
I only corrected the divisor values in the table.
