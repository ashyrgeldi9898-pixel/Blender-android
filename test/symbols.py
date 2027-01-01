#!/usr/bin/env python3
"""Name the functions of libblender.so that a crash report mentions.

Usage: symbols.py <libblender.symbols.xz from the build> < text with a back-trace
"""
import bisect
import lzma
import re
import sys

addresses, names = [], []
with lzma.open(sys.argv[1], "rt", errors="replace") as file:
    for line in file:
        address, _, name = line.rstrip("\n").split(" ", 2)
        addresses.append(int(address, 16))
        names.append(name)
for line in sys.stdin:
    match = re.search(r"#\d+ pc ([0-9a-f]+) .*libblender\.so", line)
    if match:
        address = int(match[1], 16)
        index = bisect.bisect_right(addresses, address) - 1
        print(match[0].split(" ")[0], names[index][:200], "+%d" % (address - addresses[index]))
