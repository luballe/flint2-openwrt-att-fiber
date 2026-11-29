#!/usr/bin/env python3
"""Check from OUTSIDE which TCP ports answer on your public address.

Run it on a machine that is not on your home network (a VPS, for example):

    python3 portscan.py YOUR.PUBLIC.IP

It tries ports 1-1024 plus a few common ones, 150 at a time. Only scan addresses
you own.
"""
import asyncio
import sys

EXTRA = [1900, 2222, 3389, 5000, 5060, 7000, 7547, 8000, 8080, 8443, 49152, 51820, 61001]


async def probe(ip: str, port: int, sem: asyncio.Semaphore):
    async with sem:
        try:
            _, w = await asyncio.wait_for(asyncio.open_connection(ip, port), 2.5)
            w.close()
            return port
        except Exception:
            return None


async def main(ip: str) -> None:
    ports = list(range(1, 1025)) + EXTRA
    sem = asyncio.Semaphore(150)
    found = [p for p in await asyncio.gather(*(probe(ip, p, sem) for p in ports)) if p]
    print(f"TCP ports tried: {len(ports)}; open: {found or 'none'}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    asyncio.run(main(sys.argv[1]))
