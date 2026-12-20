# Port 2 Wi-Fi prototype

There are two independent diagnostics. `d1scan` tests the spare controller
input using just a resistor and extension. `portlink` tests a Pico Wi-Fi round
trip on D0 and shows both controllers on the TV. Neither diagnostic runs
games or writes saves. Neither requires opening the console.

## Test the spare wire first (D1)

**Console result, 20 Dec 2026.** Port 2 contact 5 returned LATCH on FPGA
input **H10**. The test used slot 22 and an insulated lead measuring 1.39 kΩ
between the sockets. The sockets went directly onto the port pins because
the extension had no continuity on contact 5.

| Port 2 connection | D6 (D0) | H10 (D1) | Other matches |
|---|---|---|---|
| Empty | 1 | 1 | None |
| LATCH to D0 (3–4) | A MATCH | 1 | None |
| LATCH to D1 (3–5) | 1 | A MATCH | None |

Both inputs followed LATCH without inversion. Repeat the empty-port run to
check that H10 returns to 1 and the match disappears. The Quartus pin report
maps `cand[4]` to H10 (bank 7A) and `cand[6]` to D6 (bank 8A).

This gives us a way to leave player 2 on D0 and try the Pico on D1 without
the 157 switch. The current `portlink` core still reads the bridge on D0.
Check the external signal levels and build an H10 version before connecting
a Pico. The loopback only tested the console's own LATCH signal.

The [SNES connector](https://snes.nesdev.org/wiki/Controller_connector) calls
contact 4 D0 and contact 5 D1. They are the two contacts nearest the divider.
Some diagrams label them Data1 and Data2. Identify them by the four-contact
and three-contact groups. Looking into the other end mirrors the drawing.

```
square end       1     2      3     4    |   5     6     7     rounded end
               power clock  latch  D0   |  D1    I/O   ground
```

1. Disconnect **both** ends. Check continuity end to end on contacts 3, 4
   and 5 and check they are isolated from each other and the other contacts.
   If 5 is missing or open, try another extension with all seven contacts
   wired. A failed cable check tells us nothing about the console.
2. Build with `make out/q-d1scan.cor`. On the mounted card, record the current
   slot with `tools/sdcore list`. Copy the result to an unused slot such as
   `TESTCORES/22-q-d1scan.cor` and run `tools/sdcore use 22`. Sync and unmount.
   This is a separate diagnostic core. Leave the v8 file in slot 20 intact.
3. Keep a controller in port 1 and only the extension in port 2. In each run
   select Tools → Play SPC Files, wait for the poll counter to advance for
   a second, then photograph the whole table. Use the same setup for each
   run except for the resistor. **Switch off and disconnect the extension
   before every change.** Never probe the live console socket.
4. Start with the remote end of the extension empty. Record any MATCH already
   present. Next fit **one 1 kΩ resistor** between contacts 3 and 4 at the
   remote end. Use insulated contacts that fit without force. Check with the
   meter at the console end while unplugged for about 1 kΩ between the intended
   pair and no shorts to any other pin. No bare jumper, external supply, pad
   or other device on the test cable. Skip the test if the leads cannot be
   secured and insulated. Run again. **D6 should now show MATCH**. If it
   doesn't, stop and check the setup.
5. Move the resistor to **3 and 5** and repeat the unplugged meter checks.
   A new steady MATCH on a pin other than D6, with D6 back to baseline, is a
   D1 candidate. Remove the resistor and repeat the baseline to check it
   disappears. Report all matches and their A/B codes. If none appears, check
   the cable again. An unobserved pin, gating, pull resistors or signal levels
   could prevent detection even with a physical connection.
6. Power off, remove the test cable and restore the recorded game core on the
   card (`tools/sdcore use 20` if it was 20). Sync and unmount.

The scanner in `quartus/d1scan` reuses the normal stock-style pad poll. The
resistor returns the console's own LATCH pulse on one data input and limits
current. All 29 candidates from the [D0 scan](controllers.md#port-2-snes_load-v3-scan-23-oct-2026)
stay inputs with weak pull-ups. For each, the scanner compares samples 5 µs
after each latch edge and checks all 32 data samples stay at the second level.
Eight consecutive polls of the same polarity light MATCH. A follows P14, B
inverts it. C/D mark standard controller signatures (normal/inverted) and do
not count as loopbacks. `make sim-d1scan` exercises these cases.

## Pico purchase and bench test

- [Raspberry Pi Pico WH](https://core-electronics.com.au/raspberry-pi-pico-wh.html)
  (RP2040, Wi-Fi, factory-fitted headers), Micro-USB **data** cable, three
  female-to-female jumpers. Alternatively use a full-size solderless breadboard
  with male-to-male jumpers. No microSD or Linux installation needed.
- The [Pico W/WH](https://www.raspberrypi.com/documentation/microcontrollers/pico-series.html)
  has programmable I/O (PIO) to sample microsecond pulses independently of Wi-Fi.
  Using a Linux Pi here would require a different interface or timing engine.

**Pico only.** Leave the console, both chips and the extension disconnected.
Unplug USB before wiring. With the USB connector at the top and components facing
you, physical pins count down the left edge starting at 1.

| Jumper | Pico physical pins | Purpose |
|---|---|---|
| GP6 to GP3 | 9 to 5 | Latch |
| GP7 to GP2 | 10 to 4 | Clock |
| GP4 to GP8 | 6 to 11 | Return data |

1. Hold BOOTSEL while plugging USB into a computer. Copy the stable
   [MicroPython Pico W UF2](https://micropython.org/download/RPI_PICO_W/) onto
   RPI-RP2. It reboots. Install
   [mpremote](https://docs.micropython.org/en/latest/reference/mpremote.html)
   on the connected computer.
2. In `tools/portlink/`, create the gitignored `config.py` locally with three
   string assignments, `SSID`, `PASSWORD` and `HOMEBOX` (the IPv4 address homebox
   uses on the LAN). Use 2.4 GHz Wi-Fi with LAN access. Keep credentials off Git.
3. From that directory, copy the files and run the temporary bench program.
   It emulates the console with a second PIO state machine. It prints the Pico
   address over USB once connected. Leave it running.

   ```sh
   mpremote fs cp config.py bridge.py :
   mpremote run bench.py
   ```

4. On homebox, from the repo root, run `python3 tools/portlink/ping.py PICO_IP`
   with that address. Look for 20/20 verified round trips. The test uses UDP
   port 4242 on the Pico, accepts the configured source IP and handles only test
   words. Keep it on the LAN. No service or open listening port on homebox.
5. Stop the test with Ctrl-C. Unplug USB and **remove all three jumpers**.
   Never run the bench emulator with the console connected.

## Before cutting the cable

Use continuity mode on the **loose, unpowered** extension. Check pins 1, 2, 3,
4 and 7 go straight through and no two are shorted. The four-contact group
runs from pin 1 at the square end to pin 4 at the divider. Pin 7 is at the
rounded end. The plug and socket look mirrored. See the
[SNES connector diagram](https://wiki.superfamicom.org/schematics-ports-and-pinouts#controller-ports).
For the D0 switch design only, pins 5 and 6 can be absent. Ignore wire colours.

Check the supply on the unmodified extension. With power off, attach insulated
test leads to contacts 7 (black COM) and 1 (red V) at the controller end.
Use DC volts. Make sure adjacent contacts cannot be bridged. Plug the extension
into port 2, turn on and read the meter. Power off and unplug before moving
leads. **Stop if the reading is outside +4.5 to +5.5 V** or if the leads cannot
be secured. The connector voltage is unverified on this console. FPGA bank
settings are internal to the Super Nt and do not tell us the cable voltage.

## Adapter parts

- One extension with a controller socket. Keep the other cables intact.
- One [CD74HC4050E](https://www.digikey.com.au/en/products/detail/texas-instruments/CD74HC4050E/376792)
  to translate clock and latch to 3.3 V, and one
  [SN74AHCT157N](https://www.digikey.com.au/en/products/detail/texas-instruments/SN74AHCT157N/1567089)
  to switch between player 2 and the Pico. Use the 16-pin DIP versions.
  The AHCT part accepts the Pico's 3.3 V high at a 5 V supply. Check the
  [4050](https://www.ti.com/lit/ds/symlink/cd74hc4050.pdf) and
  [157](https://www.ti.com/lit/ds/symlink/sn74ahct157.pdf) pin diagrams.
- Two 100 nF ceramic capacitors, two 10 kΩ resistors, one 330 Ω series resistor,
  full-size breadboard, solid jumpers and two preassembled five-way screw-terminal
  to breadboard adapters with clamps rated for the actual fine stranded wire.
  Use strain relief. Loose strands and tape alone make unreliable contacts.
  A wire stripper for fine conductors is helpful. Soldering can wait.

## Adapter wiring

Work unpowered. Cut the extension once, leaving usable lengths at both ends.
Identify each conductor again by continuity to its own connector. Label each
end. Strip only enough for the terminals. Insulate any unused wires individually.
Put each IC across the centre gap. Viewed from above with the notch up,
pin 1 is top left, 8 bottom left, 9 bottom right, 16 top right.

Use separate rails for console +5 V and Pico 3V3(OUT). **Only ground is common.**
Power the Pico by USB. Keep the console supply away from Pico VBUS, VSYS, 3V3
and GPIO. Check for split breadboard rails. Put a 100 nF capacitor across each
chip's supply and ground right beside it.

| Signal | Connect together |
|---|---|
| Ground | Both cable ends 7, Pico GND (physical 3), 4050 pin 8, 157 pins 8 and 15 |
| Console supply | Both ends 1, 157 pin 16 |
| 3.3 V | Pico 3V3(OUT) physical 36, 4050 pin 1 |
| CLOCK | Both ends 2, 4050 pin 3 |
| LATCH | Both ends 3, 4050 pin 5, 157 select pin 1 |
| Clock to Pico | 4050 pin 2 to GP2 (physical 4) |
| Latch to Pico | 4050 pin 4 to GP3 (physical 5) |
| Pad data | Controller socket 4 to 157 pin 2, with 10 kΩ from pin 2 to console supply |
| Pico data | GP4 (physical 6) to 157 pin 3, with 10 kΩ from pin 3 to ground |
| Data to Super Nt | 157 pin 4 through 330 Ω to console plug 4 |
| Unused inputs | Ground 4050 pins 7, 9, 11, 14 and 157 pins 5, 6, 10, 11, 13, 14 |
| Other pins | Leave unconnected |

The two pin 4 wires **must stay separate**. Check continuity against the table,
including no shorts between supply rails or to ground. Keep signal leads short.
Start with ordinary wired pads. Extra clock pulses may affect wireless receivers
or accessories. Multitaps are outside this test.

## Console test

1. With the bench jumpers removed and console disconnected, use
   `mpremote fs cp bridge.py :main.py` then `mpremote reset`. Power off before
   attaching the adapter. Power the Pico from USB first and switch the console
   off before removing USB.
2. `make sim-portlink` checks two simulated pads and valid, corrupt and absent
   responses. `make out/q-portlink.cor` runs Quartus and the pin checker.
   With the card mounted, use `tools/sdcore list` to record the current selection
   (last known 20, v8). Copy `out/q-portlink.cor` to an unused
   `TESTCORES/21-q-portlink.cor` slot, then `tools/sdcore use 21`.
   Sync and unmount. Keep slot 20 and all .spc files intact.
3. Tools → Play SPC Files. Check both standard pad indicators. Press A separately
   on each and look for FFFF0100 on just that row. Repeat the homebox ping.
   Record the meter reading, controller types, valid count and ping results.
   If valid count increases but ping fails, inspect the clock path back to GP2.
   If it stays zero, check LAN connectivity, GP3 and the GP4 to D0 path.
   An ordinary meter cannot resolve pulse timing.
4. Power off and remove the adapter. Restore the previous slot with
   `tools/sdcore use 20` if it was 20, then sync and unmount.

## How it works and what comes next

The v8 poller captures both pads with LATCH low during reads. Between polls
the test raises LATCH for 560 µs, selecting GP4 on port 2 D0 (FPGA D6).
Both ports see the pulses. The next normal latch reloads the pads. This avoids
depending on the unmapped D1 line. The test assumes non-inverting cable signals.

After a 48 µs lead-in the FPGA sends 32 bits MSB first in 16 µs slots. CLOCK
is low for 4 µs for one or 12 µs for zero. Both sides sample at 8 µs. The Pico
sends the nonzero 16-bit challenge and its complement. On the following poll
the FPGA replies with A5, the two challenge bytes and their XOR with 5A. Zero
denotes idle. The Pico forwards the received word to homebox for verification.
This is a wiring test, one word per poll, far too slow for bulk transfers.

After the physical test, measure longer bursts and error rates with both pads.
First application is automatic save and restore. Use v8's ROM CRC and RAM length,
snapshot after writes settle, verify the complete save CRC, retain previous
versions on homebox and acknowledge only after durable storage. Restore before
releasing reset. Keep the embedded save and photo path available offline and
guard against stale offline saves overwriting newer ones. Then add live logs
and ROM uploads over the same transport. None of these applications runs in
this probe.
