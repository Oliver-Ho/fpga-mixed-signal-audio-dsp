# Mixed-Signal FPGA Audio DSP & Real-Time Control (SystemVerilog / Intel MAX 10)

End-to-end **SystemVerilog RTL** design, **Quartus Prime Lite** synthesis & static timing closure, and **mixed-signal SPI ADC/DAC hardware integration** targeting an **Intel MAX 10 FPGA (`10M50DAF484C7G` on Terasic DE10-Lite)**.

This repository showcases two maximum-difficulty (**Level 4**) open-ended hardware design challenges completed for **Imperial College London — ELEC50001 Circuits & Systems** (Oct–Nov 2026), together with mixed-signal bench verification on Keysight oscilloscopes:

1. **Challenge 5 (Level 4): Real-Time Variable-Delay Audio Echo Synthesiser** — Circular-buffer IIR echo processor built around an inferred **$8192 \times 9$-bit 2-port on-chip RAM** matched to the MAX 10 **M9K** embedded memory width, with zero-cost sign-extension attenuation and divider-free fixed-point millisecond display.
2. **Challenge 4 + Stretched Goal (Level 4): Formula 1 Starting-Light Controller & Reaction Timer** — **12-state Moore FSM** driven by cascaded clock-enable dividers, a **14-bit PRBS LFSR** generating clamped random lights-out delays ($250\text{ ms}$–$16\text{ s}$), and a millisecond reaction timer.

<p align="center">
  <img src="images/de10_lite_mixed_signal_bench.jpg" alt="Terasic DE10-Lite Intel MAX 10 FPGA connected to SPI DAC/ADC breadboard shield and analogue filter bench setup" width="560">
</p>

---

## Synthesis, Resource Utilisation & Static Timing Summary

Compiled in **Intel Quartus Prime Lite** against a $50\text{ MHz}$ (`20.0 ns`) clock constraint (`constraints/de10_lite_50mhz.sdc`) and verified in **TimeQuest Static Timing Analyzer** across industrial temperature corners:

| Design | Target Device | Logic Elements | Dedicated Registers | Embedded Memory | DSP Multipliers | $f_{\max}$ (Slow 1200mV 85°C) | $f_{\max}$ (Slow 1200mV 0°C) |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Variable-Delay Echo (`variable_echo_top`)** | `10M50DAF484C7G` | **276** / 49,760 (< 1%) | **107** | **73,728 bits (9 / 182 M9Ks)** | **0** / 288 | **147.41 MHz** | **160.26 MHz** |
| **F1 Lights & Reaction Timer (`f1_light_react`)** | `10M50DCF484C7G` | **292** / 49,760 (< 1%) | **82** | **0 bits** | **0** / 288 | **292.83 MHz** *(250 MHz I/O-limited)* | **322.27 MHz** *(250 MHz I/O-limited)* |

---

## Project 1: Variable-Delay Audio Echo Synthesiser (Level 4 — Challenge 5)

**Top-level:** [`rtl/variable_delay_echo/variable_echo_top.sv`](rtl/variable_delay_echo/variable_echo_top.sv) · **DSP Core:** [`rtl/variable_delay_echo/variable_echo.sv`](rtl/variable_delay_echo/variable_echo.sv)

Implements a real-time feedback IIR audio echo processor ($y[n] = x[n] - 0.5\,y[n - K]$) sampled at **$f_s = 10\text{ kHz}$** ($T_s = 100\ \mu\text{s}$), with live switch-selectable delay via `SW[9:0]` up to **$0.818\text{ s}$** displayed in milliseconds on `HEX2..HEX0`.

### Datapath Architecture

```mermaid
flowchart LR
    ADC["MCP3201 12-bit ADC\n(SPI, 10 kHz)"] --> SUB["Offset Removal\nx = data_in - 512"]
    SUB --> SUM["IIR Feedback Adder\ny = x - {q[8], q}"]
    SUM -->|"Truncate y[9:1] (9-bit)"| RAM["8192 x 9-bit 2-Port RAM\n(9x MAX 10 M9K Blocks)"]
    RAM -->|"q[8:0] (Sign-Extended x0.5)"| SUM
    SUM --> ADD["Offset Restore\ndata_out = y + 512"]
    ADD --> DAC["MCP4921 12-bit DAC\n(SPI, 10 kHz)"]

    DV["data_valid Falling Edge\n(dv_fall)"] --> CTR["13-bit Read Counter\nrdaddr[12:0]"]
    CTR --> RAM
    CTR --> WADD["wraddr = rdaddr + {SW[9:0], 3'b000}"]
    SW["SW[9:0]"] --> WADD
    WADD --> RAM
    SW --> MULT["Fixed-Point Scale\n(SW * 819) >> 10"]
    MULT --> DISP["bin2bcd_16 + hexto7seg\nDelay in ms (HEX2..HEX0)"]
```

### Hardware Design Highlights
* **Native M9K Memory Packing (`ram2ports.sv`):** Intel MAX 10 embedded **M9K** blocks natively configure as **9-bit** or **16-bit** word widths—not 10-bit. Truncating feedback samples to `y[9:1]` allows Quartus to infer an **$8192 \times 9$-bit** synchronous 2-port RAM using exactly **9 M9K blocks** ($73,728$ bits, zero wasted width) rather than doubling memory footprint to 16-bit words.
* **Zero-Cost Feedback Attenuation:** Reading the 9-bit signed sample `q[8:0]` back from RAM and sign-extending `{q[8], q}` to 10 bits realizes the $\times 0.5$ arithmetic right-shift in `y = x - {q[8], q}` with **zero multiplier or adder overhead**.
* **Pre-Computed Circular-Buffer Addressing (`counter13.sv`):** A 13-bit counter ($2^{13} = 8192$ words $\Rightarrow 819.2\text{ ms}$ capacity at $10\text{ kHz}$) increments on the **falling edge of `data_valid`** (`dv_fall = dv_prev & ~data_valid`), guaranteeing that both `rdaddr[12:0]` and `wraddr[12:0] = rdaddr + {SW[9:0], 3'b000}` are settled well ahead of the next `pulse_gen` read/write strobe.
* **Divider-Free Fixed-Point Millisecond Scaling:** Because the delay between write and read pointers is $\text{SW}[9:0] \times 8 \times 0.1\text{ ms} = \text{SW}[9:0] \times 0.8\text{ ms}$, multiplying `SW` by constant `10'd819` and slicing the upper 10 bits `delay[19:10]` computes $\lfloor \text{SW} \times 819 / 1024 \rfloor \approx \text{SW} \times 0.7998\text{ ms}$ ($<0.025\%$ error) using only LUTs (**0 Embedded DSP blocks**).
* **Synchronous Dual-Port RAM Read-Before-Write Edge Case (`SW = 0`):** When `SW = 0`, `wraddr` equals `rdaddr`, so both ports access the same M9K address on the same clock edge. Because synchronous read-old-data behaviour returns the value stored 8,192 cycles earlier, `SW = 0` naturally wraps around to the **maximum circular-buffer delay ($\approx 819.2\text{ ms}$)** rather than zero delay.

### Quartus RTL Viewer, Static Timing & Hardware Demo

* **Hardware Demo (with audio):** [Watch Variable-Delay Echo Synthesiser Demo (`videos/variable_delay.mp4`)](videos/variable_delay.mp4) — live real-time audio echo sweeping delay via `SW[9:0]` with millisecond readout on `HEX2..HEX0`.

![Quartus RTL Viewer of Variable-Delay Echo Synthesiser](images/variable_echo_rtl_viewer.png)

<p align="center">
  <img src="images/variable_echo_timequest_fmax.png" alt="TimeQuest Slow 1200mV 85C Fmax Summary: 147.41 MHz on MAX10_CLK1_50" width="380">
</p>

---

## Project 2: Formula 1 Starting-Light Controller & Reaction Timer (Level 4 — Challenge 4 + Stretched Goal)

**Top-level:** [`rtl/f1_reaction_timer/f1_light_react.sv`](rtl/f1_reaction_timer/f1_light_react.sv) · **FSM:** [`rtl/f1_reaction_timer/f1_react_fsm.sv`](rtl/f1_reaction_timer/f1_react_fsm.sv)

Implements a Formula 1 race-start sequence on `LEDR[9:0]` with a pseudo-random lights-out delay ($0.25\text{ s}$–$16\text{ s}$) and a millisecond human reaction timer displayed on five 7-segment displays (`HEX4..HEX0`).

### 12-State Moore FSM & Architecture

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> L1: trigger (~KEY[1]) / rst_timer=1
    L1 --> L2: tick (0.5 s)
    L2 --> L3: tick (0.5 s)
    L3 --> L4: tick (0.5 s)
    L4 --> L5: tick (0.5 s)
    L5 --> L6: tick (0.5 s)
    L6 --> L7: tick (0.5 s)
    L7 --> L8: tick (0.5 s)
    L8 --> L9: tick (0.5 s)
    L9 --> L10: tick (0.5 s)
    L10 --> WAIT: time_out (LFSR random delay 250–16000 ms)
    WAIT --> IDLE: stop (~KEY[0]) / holds reaction ms
```

### Hardware Design Highlights
* **Cascaded Clock-Enable Dividers (`clktick.sv`):** Generates single-cycle $1\text{ ms}$ (`N = 49999`) and $0.5\text{ s}$ (`N = 499` enabled by `tick_ms`) pulses directly from the $50\text{ MHz}$ master oscillator.
* **14-Bit Maximal-Length LFSR (`lfsr14.sv`):** Implements feedback tap polynomial `sreg[13] ^ sreg[12] ^ sreg[11] ^ sreg[1]` continuously cycling until state `L10` latches the value (`en_lfsr = (current_state != L10)`), combinatorially clamped to $[250, 16000]\text{ ms}$ to feed the 4-state programmable countdown timer (`delay_n.sv`).
* **Stretched Goal Reaction Timer (`counter14.sv`):** On transition from `L10` $\rightarrow$ `WAIT`, all 10 LEDs extinguish simultaneously and `en_timer` increments a 14-bit millisecond counter until active-low `KEY[0]` is pressed, latching the driver's reaction time onto `HEX4..HEX0`.
* **Architectural Trade-Off:** Two designs were evaluated for the reaction-timer extension—adding a separate 2-state (`IDLE`/`COUNT`) sub-FSM downstream versus extending the primary controller. Extending `f1_react_fsm` directly with a `WAIT` state and synchronous `en_timer`/`rst_timer` outputs was chosen to eliminate duplicated state logic and keep reset-to-start sequencing glitch-free inside one unified Moore FSM.

### Hardware Demos
* **Base Challenge 4 (Random Delay):** [Watch F1 Starting Lights Demo (`videos/f1_lights.mp4`)](videos/f1_lights.mp4) — 0.5 s LED sequence followed by pseudo-random LFSR lights-out delay displayed in milliseconds.
* **Challenge 4 Stretched Goal (Reaction Timer):** [Watch F1 Reaction Timer Demo (`videos/f1_lights_react.mp4`)](videos/f1_lights_react.mp4) — measures human reaction time in milliseconds from lights-out to `KEY[0]` press.

---

## Mixed-Signal Bench Verification (Keysight DSOX1102G)

Hardware interfacing between the DE10-Lite FPGA, external **MCP4921** 12-bit SPI DAC, **MCP3201** 12-bit SPI ADC, and breadboard **2nd-order Sallen-Key active low-pass reconstruction filter** ($f_c \approx 2.7\text{ kHz}$, MCP6002 op-amp biased from an AP431i $2.5\text{ V}$ precision shunt reference) was characterised on a Keysight DSOX1102G oscilloscope and calibrated against a handheld True-RMS multimeter.

### Measured SPI DAC vs. Filtered PWM DAC Linearity

Full-screen DC averages measured across `SW[9:0]` confirm linear conversion on both architectures while highlighting the tighter switching-noise margin of the dedicated **MCP4921 SPI DAC**:

| `SW` (Decimal) | SPI DAC Ideal | SPI DAC Measured | PWM DAC Ideal | PWM DAC Measured | `PWM − DAC` Offset |
| :---: | :---: | :---: | :---: | :---: | :---: |
| `0` | `0.000 V` | `-2.1 mV` | `0.000 V` | `-1.7 mV` | `≈ 0 mV` |
| `250` | `0.806 V` | `0.824 V` | `0.825 V` | `0.832 V` | `8 mV` |
| `500` | `1.611 V` | `1.645 V` | `1.650 V` | `1.672 V` | `27 mV` |
| `750` | `2.417 V` | `2.469 V` | `2.475 V` | `2.515 V` | `47 mV` |
| `1000` | `3.223 V` | `3.289 V` | `3.300 V` | `3.356 V` | `67 mV` |

| SPI DAC Bus Capture (`DAC_SDI` & `DAC_CS`) | Switching-Noise Settling (`109 mV` SPI vs. `197 mV` PWM) |
| :---: | :---: |
| ![SPI DAC Bus Waveform](images/spi_dac_bus_capture.jpg) | ![SPI vs PWM Switching Noise Settling at 200 ns/div](images/spi_vs_pwm_switching_noise.jpg) |

| SPI DAC vs. Filtered PWM DAC ($97.6\text{ Hz}$) | MCP3201 SPI ADC Calibration (`1.94 V` DMM vs. `1.950 V` FPGA) |
| :---: | :---: |
| ![SPI DAC vs Sallen-Key Filtered PWM at 98 Hz](images/spi_vs_pwm_dac_98hz.jpg) | ![ADC Multimeter Calibration: 01.94 V DMM vs 1.950 V on DE10-Lite](images/adc_multimeter_calibration.jpg) |

**High-Frequency Sampling & Reconstruction Filter Behaviour ($6.25\text{ kHz}$):**
Below, the discrete $50\text{ kSPS}$ SPI DAC output (Ch1 yellow, 8 samples/cycle, $3.18\text{ V}_{\text{pp}}$) clearly exhibits sample-and-hold staircase quantization, while the 2nd-order Sallen-Key low-pass filter ($f_c \approx 2.7\text{ kHz}$, Ch2 green, $780\text{ mV}_{\text{pp}}$) attenuates higher harmonics to recover a smooth fundamental waveform:

<p align="center">
  <img src="images/dac_quantization_vs_sallen_key_6khz.jpg" alt="6.25 kHz SPI DAC staircase quantization vs 2nd-order Sallen-Key low-pass filtered reconstruction" width="560">
</p>

---

## Repository Structure

```text
fpga-mixed-signal-audio-dsp/
├── rtl/
│   ├── variable_delay_echo/       # Challenge 5: M9K 2-port RAM variable-delay echo synthesiser
│   │   ├── variable_echo_top.sv
│   │   ├── variable_echo.sv
│   │   ├── ram2ports.sv
│   │   └── counter13.sv
│   ├── f1_reaction_timer/         # Challenge 4 + Stretched Goal: 12-state FSM, LFSR & reaction timer
│   │   ├── f1_light_react.sv
│   │   ├── f1_react_fsm.sv
│   │   ├── lfsr14.sv
│   │   ├── delay_n.sv
│   │   └── counter14.sv
│   └── common/                    # Reusable RTL modules authored for DE10-Lite
│       ├── clktick.sv
│       ├── pulse_gen.sv
│       ├── pwm.sv
│       └── hexto7seg.sv
├── constraints/
│   └── de10_lite_50mhz.sdc        # 50 MHz TimeQuest clock constraint
├── images/                        # Hardware bench photo, RTL/STA captures, Keysight scope waveforms
├── videos/                        # Compressed H.264 hardware demo videos (echo, F1 lights, reaction timer)
├── .gitignore                     # Ignores Quartus db/output_files/bitstreams and LTSpice outputs
└── README.md
```

---

## External Course IP & Academic Integrity Note
To respect course IP and academic integrity, staff-supplied Imperial College London ELEC50001 library modules authored by Prof. Peter Cheung (`spi2adc.sv`, `spi2dac.sv`, and `bin2bcd_16.sv`) and lab handout PDFs are **intentionally omitted** from this public repository. All `.sv` modules included here are my own original SystemVerilog implementations.
