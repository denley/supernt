#!/usr/bin/env python3
"""Run a round-trip test through the Pico W and the portlink FPGA core."""
import argparse
import random
import socket
import time


def probe(sock, token, timeout=0.4):
    hi, lo = divmod(token, 256)
    expected = b"SNT2" + bytes((0xA5, hi, lo, 0x5A ^ hi ^ lo))
    start = time.monotonic()
    sock.send(b"SNT1" + bytes((hi, lo)))
    while (remaining := start + timeout - time.monotonic()) > 0:
        sock.settimeout(remaining)
        try:
            if sock.recv(64) == expected:
                return time.monotonic() - start
        except TimeoutError:
            break
    return None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pico", help="Pico's LAN IPv4 address")
    parser.add_argument("-n", type=int, default=20, help="number of challenges")
    args = parser.parse_args()
    if not 1 <= args.n <= 65535:
        parser.error("use 1 to 65535 challenges")
    passed = 0
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
        sock.connect((args.pico, 4242))
        for token in random.sample(range(1, 65536), args.n):
            elapsed = probe(sock, token)
            result = "no matching reply" if elapsed is None else f"{elapsed*1000:.1f} ms"
            print(f"{token:04X}  {result}", flush=True)
            passed += elapsed is not None
            time.sleep(0.1)
    print(f"{passed}/{args.n} verified round trips")
    return int(passed != args.n)


if __name__ == "__main__":
    raise SystemExit(main())
