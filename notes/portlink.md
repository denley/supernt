# Port 2 Wi-Fi prototype

**1 Jan 2027.** The Pico-only bench passed. The first console prototype will
use the existing five-wire plug and return data on D0 in place of player 2.
The v2 core and wiring guide below still target D1 for eventual two-player
support. Adapt the core and wiring for D0 before testing with the console.

`d1scan` tests the spare controller input with a resistor. `portlink` tests a
Pico Wi-Fi round trip on D1 and shows both controllers on the TV. The optional
`portmeter` diagnostic holds the outputs steady for a DC meter. These tests
run without opening the console and do not run games or write saves.

**[Printable shopping list, wiring diagram and bench checks](portlink-build.html).**
Open the local HTML file in a browser and print at A4 with browser headers
and footers off. The guide is self-contained. The pin mapping is confirmed
on the console. The isolated adapter is a proposed build awaiting bench tests.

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

Both inputs followed LATCH without inversion. With the lead removed, H10
returned to 1 and all 29 rows were clear of matches. The Quartus pin report
maps `cand[4]` to H10 (bank 7A) and `cand[6]` to D6 (bank 8A).

The v2 `portlink` core leaves player 2 on D0 and samples the Pico on D1.
The loopback tested the console's own LATCH signal. It does not tell us the
external voltage levels or whether D1 accepts a 3.3 V high.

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

**Bench result, 1 Jan 2027.** Pico 2 WH running MicroPython 1.30.0. All three
jumper pairs checked out in both directions. The PIO loopback passed 20/20
frames and homebox verified 20/20 Wi-Fi round trips (55.4 ms mean, including
the emulated console polls). No adapter or console was connected. The test
used a temporary host mount and left no credentials or test code on the Pico.
Use an explicit soft reset before each mount to clear old imports and avoid
PIO allocation errors on repeat runs.

- [Pico 2 WH](https://core-electronics.com.au/raspberry-pi-pico-2-wh-with-headers.html)
  (RP2350, Wi-Fi, factory-fitted headers) or an existing Pico WH (RP2040).
  Use a Micro-USB **data** cable and three
  female-to-female jumpers. Alternatively use a full-size solderless breadboard
  with male-to-male jumpers. No microSD or Linux installation needed.
- Both [wireless Pico models](https://www.raspberrypi.com/documentation/microcontrollers/pico-series.html)
  have programmable I/O (PIO) to sample microsecond pulses independently of Wi-Fi.
  Using a Linux Pi here would require a different interface or timing engine.

**Pico only.** Leave the console and adapter disconnected.
Unplug USB before wiring. With the USB connector at the top and components facing
you, physical pins count down the left edge starting at 1.

| Jumper | Pico physical pins | Purpose |
|---|---|---|
| GP6 to GP3 | 9 to 5 | Latch |
| GP7 to GP2 | 10 to 4 | Clock |
| GP4 to GP8 | 6 to 11 | Return data |

1. Hold BOOTSEL while plugging USB into a computer. Copy the matching stable
   MicroPython UF2 onto the USB drive that appears. Use
   [Pico 2 W](https://micropython.org/download/RPI_PICO2_W/) for the 2 WH or
   [Pico W](https://micropython.org/download/RPI_PICO_W/) for the original WH.
   It reboots. Install
   [mpremote](https://docs.micropython.org/en/latest/reference/mpremote.html)
   on the connected computer.
2. From `tools/portlink/` on the connected computer, run the USB-only test first.
   This works for either D0 or D1. It uses the same two PIO programs as the
   Wi-Fi bench test, with no credentials or scripts installed on the Pico.

   ```sh
   mpremote soft-reset mount . exec 'import bench; bench.selftest()'
   ```

   Expect `PASS 20/20 Pico loopback frames in both directions`. This checks
   the three jumpers and PIO timing, including the clock pulse widths. It
   does not exercise the isolators, buffer, network or console. If it fails,
   unplug USB before checking the indicated pair and rerun after reconnecting.
3. For Wi-Fi, in `tools/portlink/`, create the gitignored `config.py` locally with three
   string assignments, `SSID`, `PASSWORD` and `HOMEBOX` (the IPv4 address homebox
   uses on the LAN). Use 2.4 GHz Wi-Fi with LAN access. Keep credentials off Git.
4. Mount that directory over USB and run the temporary bench program.
   It emulates the console with a second PIO state machine. It prints the Pico
   address over USB once connected. Leave it running.

   ```sh
   mpremote soft-reset mount . run bench.py
   ```

5. On homebox, from the repo root, run `python3 tools/portlink/ping.py PICO_IP`
   with that address. Look for 20/20 verified round trips. The test uses UDP
   port 4242 on the Pico, accepts the configured source IP and handles only test
   words. Keep it on the LAN. No service or open listening port on homebox.
6. Stop the test with Ctrl-C. Unplug USB and **remove all three jumpers**.
   Never run the bench emulator with the console connected.

## D1 adapter plan for v2

**Do not connect Pico GPIO directly to the port.** The D1 loopback confirms
the signal path only. The [v1 adapter](https://github.com/denley/supernt/blob/6f143ff/notes/portlink.md#adapter-parts)
switched D0 and used the same chip to drive the return signal at the console
supply level. The
[isolated build](portlink-build.html) uses two ADuM1201 modules and a
74HC125 with its data input tied low. The return signal controls the active-low
enable. GP4 low pulls D1 down through 1 kΩ. GP4 high releases D1. The return
relies on the console input rising again before the diagnostic samples it.
The 1 kΩ limits current and the isolators handle the voltage change.

| Contact | Function in v2 |
|---|---|
| 1 and 7 | Pass power and ground to the controller. Keep both on the console side of an isolated adapter. |
| 2 and 3 | Pass CLOCK and LATCH to the controller. Translate them to Pico GP2 and GP3. |
| 4 | Pass player 2 data straight through to D6. |
| 5 | Reserve the console side for the bridge return from GP4 via a suitable interface to H10. Isolate the controller side. |
| 6 | Unused by the bridge. |

For galvanic isolation use separate supplies and grounds on the two sides.
A standalone power bank can power the Pico during testing. A grounded USB
connection or shared test instrument can bypass the isolation barrier.
Only a non-isolated translator needs a shared signal ground.

Use a console plug with a verified contact 5. The existing five-wire extension
can supply a controller socket, but its console plug cannot carry D1 as wired.
Keep it intact until the console plug and voltage translation are sorted.
Use standard wired pads for initial tests. Extra clocks could affect other
accessories. A multitap would also need D1.

### Supply check

Use continuity mode on the **loose, unpowered** extension. Check pins 1, 2, 3,
4 and 7 go straight through and no two are shorted. The four-contact group
runs from pin 1 at the square end to pin 4 at the divider. Pin 7 is at the
rounded end. The plug and socket look mirrored. See the
[SNES connector diagram](https://wiki.superfamicom.org/schematics-ports-and-pinouts#controller-ports).
Ignore wire colours. Check contact 5 separately on the proposed console plug.

Check the supply on the unmodified extension. With power off, attach insulated
test leads to contacts 7 (black COM) and 1 (red V) at the controller end.
Use DC volts. Make sure adjacent contacts cannot be bridged. Plug the extension
into port 2, turn on and read the meter. Power off and unplug before moving
leads. **Stop if the reading is outside +4.5 to +5.5 V** or if the leads cannot
be secured.

**20 Dec 2026, port 2.** Measured +4.98 V DC from pin 1 to pin 7 and
+4.52 V DC from CLOCK (pin 2) to pin 7 both before and during the D1 scan.
Use a 5 V-capable interface. The available current, loaded signal levels
and D1 input thresholds remain unknown.

For an estimate of the idle CLOCK voltage, power down and disconnect the
extension. Secure the red voltage lead to contact 2 instead of 1 and leave
black on 7. Reconnect and run `d1scan` with the meter in DC volts. In
`quartus/common/pad_poll.sv` the FPGA drives CLOCK high except for 33 low
pulses of about 0.605 µs per 16.173 ms poll (99.88% high). The reading
approximates the idle level at the connector. It cannot establish pulse
shape or polarity. LATCH is high for just 8.3 µs per poll at the FPGA, so
a DC reading cannot establish its high level.

For the proposed [ADuM1201](https://www.analog.com/media/en/technical-documentation/data-sheets/ADuM1200_1201.pdf),
the guaranteed high input requires at least 0.7 × the local supply, about
3.49 V at 4.98 V. Verify signal levels and power-off behaviour before
connecting an adapter. The isolator output can go high even with
the Pico side unpowered. Connect it to the buffer enable only. This releases
D1 when the isolator defaults high. Never add the battery test pull-up to
the console wiring.

### Optional DC troubleshooting

If signal levels need debugging, `make sim-portmeter` tests the sequence and
`make out/q-portmeter.cor` builds a standalone diagnostic using the same
controller pin assignments as portlink. With the bridge disconnected, measure
one signal per run on the extension, using the precautions above. Leave black
on 7 and secure red on 2 (CLOCK) or 3 (LATCH) before connecting power.
The display shows the FPGA drive state, not a voltage measurement. The cycle
repeats in eight-second phases (idle, LATCH high, idle, CLOCK low). This
test does not measure pulse timing or establish the safe D1 drive voltage.

## Console test

1. `make sim-portlink` checks two simulated pads and valid, corrupt and absent
   responses. `make out/q-portlink.cor` runs Quartus and the pin checker.
   With the card mounted, use `tools/sdcore list` to record the current selection
   (22 for the scanner, 20 for the v8 game core). Copy `out/q-portlink.cor` to
   an unused `TESTCORES/21-q-portlink.cor` slot, then `tools/sdcore use 21`.
   Sync and unmount. Keep slot 20 and all .spc files intact.
2. Start with two standard wired pads plugged directly into the console.
   Select Tools → Play SPC Files. Check for v2, D1 (H10) and two standard pad
   indicators. Press A separately on each and look for FFFF0100 on just that
   row. With the bridge absent the valid count should stay zero.
3. Only proceed once the D1 adapter and signal levels have been verified. With
   the bench jumpers removed and console disconnected, use
   `mpremote fs cp config.py :config.py + fs cp bridge.py :main.py` then
   `mpremote reset`. This step stores the Wi-Fi settings on the Pico. Power off before
   attaching the adapter. Power the Pico from USB first and switch the console
   off before removing USB. Repeat the pad test and the homebox ping together.
   Record the meter reading, controller types, valid count and ping results.
   If valid count increases but ping fails, inspect the clock path back to GP2.
   If it stays zero, check LAN connectivity, GP3 and the GP4 to D1 path.
   An ordinary meter cannot resolve pulse timing.
4. Power off and remove the adapter. To resume playing games, restore v8
   with `tools/sdcore use 20`, then sync and unmount.

## How it works and what comes next

The v8 poller captures both pads with LATCH low during reads. Between polls
the test raises LATCH for 560 µs. The Pico recognises this long pulse and
sends data on port 2 D1 (H10). D0 (D6) stays connected to player 2. Both
ports see the pulses. The next normal latch reloads the pads. The test
assumes non-inverting cable signals.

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
