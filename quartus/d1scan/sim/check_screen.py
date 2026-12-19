"""Check the pin name, state nibble and MATCH flag in every scan table cell."""
import re
from pathlib import Path

assignments = Path("quartus/d1scan/pins.tcl").read_text()
pins = {int(i): name for name, i in re.findall(
    r"set_location_assignment PIN_(\w+) -to cand\[(\d+)\]", assignments)}
screen = [int(x, 16) for x in Path("build/d1scan/screen.hex").read_text().split()]
seen = set()
for k, cell in enumerate(screen):
    if cell & 0x9000 != 0x1000 or cell & 127 != ord("M"):
        continue
    index = (cell >> 7) & 31
    label = "".join(chr(x & 127) for x in screen[k-7:k-3]).strip()
    state = screen[k-2]
    assert label == pins[index], (label, pins[index])
    assert state & 0x8000 and (state >> 8) & 31 == 3 + index // 8 and state & 15 == index % 8, label
    assert index not in seen, label
    seen.add(index)
assert seen == set(range(29)) and pins[6] == "D6"
print("PASS all 29 pin labels, state nibbles and MATCH flags")
