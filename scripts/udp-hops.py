#!/usr/bin/env python3
"""Trace how far UDP packets to a fixed destination port travel.

Ordinary traceroute changes the destination port on every probe, so it cannot
answer "does the path treat port A differently from port B?". This sends one
probe per TTL to a FIXED port and reports which hop answered.

    sudo python3 udp-hops.py HOST PORT [PORT ...]

Needs root for the raw ICMP socket. Linux only. Private hops are printed in
full; public ones are shortened to their first two octets.
"""
import select
import socket
import sys
import time


def trace(dst: str, port: int, max_ttl: int = 14) -> str:
    icmp = socket.socket(socket.AF_INET, socket.SOCK_RAW, socket.IPPROTO_ICMP)
    icmp.setblocking(False)
    hops = []
    for ttl in range(1, max_ttl + 1):
        src_port = 41000 + ttl
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.setsockopt(socket.IPPROTO_IP, socket.IP_TTL, ttl)
        s.bind(("", src_port))
        s.sendto(b"x" * 20, (dst, port))
        hop, start = "*", time.time()
        while time.time() - start < 1.2:
            ready, _, _ = select.select([icmp], [], [], 0.3)
            if not ready:
                continue
            data, addr = icmp.recvfrom(512)
            ihl = (data[0] & 15) * 4
            inner = data[ihl + 8:]                    # the IP header we sent, echoed back
            il = (inner[0] & 15) * 4
            sport = int.from_bytes(inner[il:il + 2], "big")
            dport = int.from_bytes(inner[il + 2:il + 4], "big")
            if data[ihl] == 11 and dport == port and sport == src_port:   # time exceeded, ours
                o = addr[0].split(".")
                private = o[0] == "10" or (o[0] == "192" and o[1] == "168") or (o[0] == "172" and 16 <= int(o[1]) <= 31)
                hop = addr[0] if private else f"{o[0]}.{o[1]}.x.x"
                break
        s.close()
        hops.append(f"{ttl}:{hop}")
    icmp.close()
    return f"port {port}: " + "  ".join(hops)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    for p in sys.argv[2:]:
        print(trace(sys.argv[1], int(p)))
