# Pico-only test with three jumper wires. Disconnect ALL console wiring.
# GP6 -> GP3 LATCH, GP7 -> GP2 CLOCK, GP4 -> GP8 data.
import time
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


def start_console():
    master = rp2.StateMachine(1, console, freq=1000000, set_base=Pin(6),
                              sideset_base=Pin(7), in_base=Pin(8, Pin.IN))
    master.active(1)
    return master


def response(token):
    return 0xA5000000 | (token << 8) | (0x5A ^ (token >> 8) ^ (token & 255))


def selftest():
    # Run from USB with no network or config.py. Each frame lasts ~560 us.
    print("Pico-only loopback. No Super Nt.")
    master = start_console()
    sm = bridge.start()
    try:
        for i in range(20):
            token = (0x1234 + i * 0x9e37) & 0xffff
            request = (token << 16) | (token ^ 0xffff)
            reply = response(token)
            sm.put(request)
            master.put(reply)
            time.sleep_ms(2)
            if not master.rx_fifo() or not sm.rx_fifo():
                raise RuntimeError("Missing frame. Check LATCH GP6-GP3 and CLOCK GP7-GP2")
            received = master.get()
            if received != request:
                raise RuntimeError("Check GP4-GP8 data: got %08x, expected %08x" %
                                   (received, request))
            received = sm.get()
            if received != reply:
                raise RuntimeError("Check GP7-GP2 clock: got %08x, expected %08x" %
                                   (received, reply))
        print("PASS 20/20 Pico loopback frames in both directions")
    finally:
        master.active(0)
        sm.active(0)
        for gp in (4, 6, 7):
            Pin(gp, Pin.IN)


def serve():
    master = start_console()
    reply = response(0)

    def exchange():
        nonlocal reply
        master.put(reply)
        word = master.get()
        token = word >> 16
        if token ^ (word & 0xffff) != 0xffff:
            token = 0
        reply = response(token)

    print("Pico-only test. No Super Nt.")
    bridge.serve(bridge.start(), exchange)


if __name__ == "__main__":
    serve()
