# Super Nt SPC player for firmware 5.5

2 Jan 2027, offline comparison of the two [official SPC downloads](https://www.analogue.co/support/super-nt/guide/play-spcs).
Analogue lists the new player for both the original Super Nt and Super Nt+ in the guide
and mentions it in the [5.5 release notes](https://www.analogue.co/support/super-nt/firmware/5.5).

**No new SD save path found.** The FPGA can already return SDRAM data if the PIC32
asks. Both players expose the same two memory regions and the same ordinary status
register addresses. The new single-bit response appears related to video timing.
Only the [JB7.2 save probe](hardware-tests.md#save-probe-19-q-snes_load-v72-24-oct-0955-results-no-save-handling)
measured actual PIC traffic. We have no such capture for 5.5. The FPGA file alone
cannot tell us what that firmware reads, what it writes to SD or which cores it accepts.

## Images

- [5.3 and earlier](https://assets.analogue.co/firmware/461af105f2201aa9fffb0fdaa0db41c0/spc.cor)
  `spc.cor`, 2,632,660 bytes, byte-identical to our JB7.2 original.
  SHA-256 `dd6f287f95d007daadc9a8d1d0af8a02504a58acb143ec63fcfd8141c74cfbf6`.
- [5.5 and later](https://assets.analogue.co/firmware/a4c7f803464a08955e0db90ac06bf33e/SPC.SNC)
  `SPC.SNC`, 2,632,676 bytes. SHA-256
  `823bdc8feadab99a5ae961c218053e9350f95320e05f98bfad10a5353a691f8b`.
  A 16-byte prefix of unknown purpose precedes a bit-reversed Cyclone V image.
  Both images decode cleanly with mistral (5CEBA4F23C8). No console or card changes.

| Decoded feature | 5.3 / JB7.2 | 5.5 |
|---|---:|---:|
| Route records | 154,796 | 183,508 |
| M10K blocks with settings | 121 | 176 |
| Of those, blank (all ones on disk) | 81 | 141 |
| DSP blocks with settings | 52 | 58 |
| fPLLs | 4 | 4 |

The extra RAM is mostly blank at startup. 26 nonblank M10K images match exactly
by contents, including the [sequencer and Gaussian table](spc-core.md#block-ram-m10k-layout)
(old 030.019 → new 038.020 and 038.033 → 022.011). This doesn't establish what all
the new RAM does. With 74.25 MHz references the link still runs at 42.686 MHz.
The new design also has a 42.955 MHz clock from FPLL.000.000 C5.

## Controller and link changes

- Port 2 D0 (D6) now feeds an inverted input register, `036.033.9.FFB1`, in the
  controller clock domain. The old player used only T12. Port 2 D1 (H10) remains
  unrouted. J13 and K16 still share a clock driver. D6 alone doesn't establish
  which controllers can operate the UI.
- D12 gains an input path and open-drain output. Its driver also gates logic
  from the two controller paths going to B6 and AB17. These three pins were
  labelled CS# in our [SDRAM work](sdram.md). Recheck their roles before
  extrapolating our original board's pin assignments to the Plus.
- The same 13 PIC bus pins are present. Previously all eight data pins shared
  one output enable. In 5.5 V21 (D0) has a special case for a read at physical
  selector **A[2:0] = 6**. This is separate from the 32-bit address `0x2006_0000`.
  The decoded output enable is ordinary OE OR that read condition. The data
  selects `052.023.9.FFB0` during that read, otherwise ordinary bit 0.
- That flag toggles on a rising edge of `M049.023.6.FFB1`, a sampled inversion
  of the signal driving F10 (`M042.018.2.FFB0`). F10's logic shares a RAM bit
  (`M10K.038.018:DATAAOUT.3`) with VSYNC on P16 and feeds DE logic on M16.
  Likely a video timing flag. Exact meaning and PIC usage unknown. Checked all
  32 OE, 64 data and 8 toggle truth-table combinations.

## Ordinary read mux

Both images select the following sources. The masks describe which bits can carry
data. An address match doesn't imply that the PIC actually uses it.

| Address example | Mask | Source |
|---|---|---|
| `0x0000_0000` | FF | G1, low bit first H11 J11 G12 F12 J7 J9 K7 N8 |
| `0x0100_0000` | FF | G2, low bit first A10 B10 A9 A8 A12 C16 B12 B11 |
| `0x2000_0000` through `0x2003_0000`, step 0x10000 | FF FF FF 07 | Controller capture registers |
| `0x2004_0000` | 03 | Video PLL status, bit 1 from LOCK0 |
| `0x2006_0000` | 0A | Two video-domain flags |
| `0x2008_0000` | 03 | Controller type in the old player |
| `0x2009_0000` | FF | Eight held bits, purpose unknown |

Checked all 512 combinations of the nine address selects and all data inputs
per output bit in the decoded combinational muxes. Bits 31–28 select the region,
24 picks G1/G2 in region 0, and 19–16 select registers in region 2. Other
combinations return zero. The memory pin order matches bit for bit. The [old
read map](pic-link.md#read-data-latched-address-map) needed one correction.
`021.018.2.FFT1` duplicates `021.018.2.FFT0` (address bit 17), so bit 1 of
`0x2006` selects `025.019.4.FFT0`, distinct from the PLL lock at `0x2004`.

For a repeat check, use the existing tools with the downloads in `firmware/`.

```sh
mkdir -p build
make tools/mistral-cv build/hmc-bypass.txt build/f23-pins.txt tools/pllinfo
tail -c +17 firmware/SPC.SNC > build/55.cor
python3 -I tools/bitrev.py build/55.cor build/55.rbf
tools/mistral-cv decomp 5CEBA4F23C8 build/55.rbf build/55.bt
python3 -I tools/pinmap.py build/55.bt build/f23-pins.txt --hmc build/hmc-bypass.txt
python3 -I tools/pllpatch.py decode build/55.bt
python3 -I tools/netlist.py build/55.bt --back 7 --fwd 2 V21 W22 W21 Y22 Y21 AA22 AB22 AB21 U22 U21 AA19 AA20 AB20 D6 T12
```

5.5 mux registers in D0–D7 order (short names from `netlist.py`):
`043.031.2.FFB0 040.031.7.FFT0 041.031.0.FFT0 041.031.1.FFT0 043.031.3.FFT0 041.031.4.FFT0 043.031.8.FFT0 043.031.9.FFT0`.
Address selects for bits 31, 30, 29, 28, 24, 19, 18, 17, 16 respectively:
`044.024.7.FFB0 044.024.6.FFT0 044.024.2.FFT1 044.024.8.FFT1 044.027.8.FFB0 044.028.9.FFB0 044.024.3.FFB0 044.028.6.FFB0 047.027.6.FFB0`.

**Model caveat.** One-hot address writes via A=0,1,4,5 then A=3 reproduced
eight of the nine selects directly in simulation after the startup counter
expired. For bit 17 the model decodes the same signal as both enable and
synchronous clear at `050.024.7.FFT0/1`, making both registers constant zero.
Ignoring that clear in the scratch simulation reproduced all nine. The W22
(D1) path for the third address byte also supports bit 17. Treat that mapping
as likely. No changes made to the shared decoder.
