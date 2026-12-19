# Pico-only test with three jumper wires. Disconnect ALL console wiring.
# GP6 -> GP3 LATCH, GP7 -> GP2 CLOCK, GP4 -> GP8 data.
import rp2
from machine import Pin
import bridge


@rp2.asm_pio(set_init=rp2.PIO.OUT_LOW, sideset_init=rp2.PIO.OUT_HIGH,
             out_shiftdir=rp2.PIO.SHIFT_LEFT, in_shiftdir=rp2.PIO.SHIFT_LEFT)
def console():
    # 1 MHz. Mirror the timing of quartus/portlink, without pad polls.
    wrap_target()
    pull().side(1)
    set(pins, 1).side(1) [15]
    nop().side(1) [15]
    set(y, 31).side(1) [15]
    label("bit")
    out(x, 1).side(0) [2]
    jmp(not_x, "zero").side(0)
    nop().side(1) [3]
    in_(pins, 1).side(1) [2]
    jmp("tail").side(1)
    label("zero")
    nop().side(0) [3]
    in_(pins, 1).side(0) [3]
    label("tail")
    jmp(y_dec, "bit").side(1) [3]
    set(pins, 0).side(1)
    push().side(1)
    wrap()


def exchange():
    global reply
    master.put(reply)
    word = master.get()
    token = word >> 16
    if token ^ (word & 0xffff) != 0xffff:
        token = 0
    reply = 0xA5000000 | (token << 8) | (0x5A ^ (token >> 8) ^ (token & 255))


print("Pico-only test. No Super Nt.")
reply = 0xA500005A
master = rp2.StateMachine(1, console, freq=1000000, set_base=Pin(6),
                          sideset_base=Pin(7), in_base=Pin(8, Pin.IN))
master.active(1)
bridge.serve(bridge.start(), exchange)
