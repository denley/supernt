# MicroPython on a Pico W / WH. Test firmware only. See notes/portlink.md.
import network
import rp2
import socket
import time
from machine import Pin


@rp2.asm_pio(out_init=rp2.PIO.OUT_LOW, out_shiftdir=rp2.PIO.SHIFT_LEFT,
             in_shiftdir=rp2.PIO.SHIFT_LEFT)
def wire():
    # 2 MHz, GP2 = CLOCK, GP3 = LATCH, GP4 = return data.
    wrap_target()
    label("sync")
    wait(0, pin, 1)
    wait(1, pin, 1) [31]
    jmp(pin, "frame")       # only the bridge holds LATCH for >16 us
    jmp("sync")
    label("frame")
    set(x, 0)
    pull(noblock)           # send zeros if the Wi-Fi side has no request
    set(y, 31)
    label("bit")
    wait(0, pin, 0)
    out(pins, 1) [14]
    in_(pins, 1)            # sample CLOCK 8 us after its falling edge
    wait(1, pin, 0)
    jmp(y_dec, "bit")
    push(noblock)
    wrap()


def serve(sm, bench=None):
    from config import SSID, PASSWORD, HOMEBOX

    wlan = network.WLAN(network.STA_IF)
    wlan.active(True)
    wlan.connect(SSID, PASSWORD)
    for _ in range(120):
        if wlan.isconnected():
            break
        time.sleep_ms(250)
    else:
        raise RuntimeError("Wi-Fi connection failed, WLAN status %s" % wlan.status())
    print("Port 2 probe", wlan.ifconfig()[0])
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("0.0.0.0", 4242))
    sock.settimeout(0.005)
    peer = None
    next_frame = time.ticks_ms()
    while True:
        if bench and time.ticks_diff(time.ticks_ms(), next_frame) >= 0:
            bench()
            next_frame = time.ticks_add(time.ticks_ms(), 16)
        try:
            packet, addr = sock.recvfrom(32)
        except OSError:
            packet = None
        if packet and addr[0] == HOMEBOX and len(packet) == 6 and packet[:4] == b"SNT1":
            token = int.from_bytes(packet[4:], "big")
            if token and not sm.tx_fifo():
                sm.put((token << 16) | (token ^ 0xffff))
                peer = addr
                deadline = time.ticks_add(time.ticks_ms(), 250)
        if peer and time.ticks_diff(deadline, time.ticks_ms()) <= 0:
            peer = None
        while sm.rx_fifo():
            word = sm.get()
            # Forward the FPGA's actual reply. Only the host checks its value.
            if peer and word != 0xA500005A:
                sock.sendto(b"SNT2" + word.to_bytes(4, "big"), peer)
                peer = None


def start():
    latch = Pin(3, Pin.IN)
    sm = rp2.StateMachine(0, wire, freq=2000000, in_base=Pin(2, Pin.IN),
                          jmp_pin=latch, out_base=Pin(4, Pin.OUT, value=0))
    sm.active(1)
    return sm


if __name__ == "__main__":
    serve(start())
