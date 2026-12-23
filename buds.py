#!/usr/bin/env python3
"""Talk to Nothing / CMF earbuds over Bluetooth RFCOMM.

Usage: buds.py AA:BB:CC:DD:EE:FF

Holds one connection while the earbuds are linked. Prints the earbuds' state
as one JSON object per line on stdout whenever it changes, and takes commands
as JSON lines on stdin: {"set": "anc", "value": "off"}. Exits when stdin
closes or the link drops. Standard library only.
"""

import json
import os
import re
import select
import signal
import socket
import sys
import time

HEADER = b"\x55\x60\x01"
CHANNELS = [16, 15] + [c for c in range(1, 31) if c not in (15, 16)]
REFRESH_SECONDS = 60
RING_SECONDS = 8

# Requests. A reply carries the same code with the top bit cleared.
GET = {
    "battery": 0xC007,
    "anc": 0xC01E,
    "eq": 0xC050,
    "bass": 0xC04E,
    "latency": 0xC041,
    "inear": 0xC00E,
    "spatial": 0xC04F,
    "firmware": 0xC042,
}
# Frames the earbuds send on their own.
NOTIFY = {0xE001: "battery", 0xE003: "anc"}
FIELD = {**{cmd & 0x7FFF: key for key, cmd in GET.items()}, **NOTIFY}

CMD_RING = 0xF002
CMD_IN_EAR = 0xF004
CMD_ANC = 0xF00F
CMD_EQ = 0xF01D
CMD_LATENCY = 0xF040
CMD_BASS = 0xF051
CMD_SPATIAL = 0xF052

ANC = {"off": 5, "transparency": 7, "low": 3, "mid": 2, "high": 1, "adaptive": 4}
ANC_NAMES = {v: k for k, v in ANC.items()}
EQ_PRESETS = range(0, 7)
BATTERY_SLOTS = {2: "left", 3: "right", 4: "case", 6: "single"}


def crc16(data):
    crc = 0xFFFF
    for byte in data:
        crc ^= byte
        for _ in range(8):
            crc = (crc >> 1) ^ 0xA001 if crc & 1 else crc >> 1
    return crc


def encode(command, operation, payload=b""):
    frame = HEADER + command.to_bytes(2, "little") + bytes([len(payload), 0, operation]) + payload
    return frame + crc16(frame).to_bytes(2, "little")


def decode(buffer):
    """Take complete frames out of a bytearray, returning (command, payload) pairs."""
    frames = []
    while True:
        start = buffer.find(HEADER[0])
        if start < 0:
            buffer.clear()
            return frames
        del buffer[:start]
        if len(buffer) < 8:
            return frames
        if buffer[:3] != HEADER:
            del buffer[0]
            continue
        total = 8 + buffer[5] + 2
        if len(buffer) < total:
            return frames
        if crc16(buffer[: total - 2]) != int.from_bytes(buffer[total - 2 : total], "little"):
            del buffer[0]
            continue
        frames.append((int.from_bytes(buffer[3:5], "little"), bytes(buffer[8 : total - 2])))
        del buffer[:total]


def parse(key, data):
    """Decode one reply payload. None means it did not make sense."""
    if key == "battery":
        if not data:
            return None
        cells = {}
        for i in range(data[0]):
            pair = data[1 + i * 2 : 3 + i * 2]
            if len(pair) == 2 and pair[0] in BATTERY_SLOTS and pair[1] & 0x7F <= 100:
                cells[BATTERY_SLOTS[pair[0]]] = {"level": pair[1] & 0x7F, "charging": bool(pair[1] & 0x80)}
        return cells
    if key == "anc":
        return ANC_NAMES.get(data[1]) if len(data) >= 2 and data[0] == 1 else None
    if key == "eq":
        return data[0] if data and data[0] in EQ_PRESETS else None
    if key == "bass":
        # Byte 2 is twice the level the app shows (1-5).
        return {"on": data[0] == 1, "level": min(5, max(1, data[1] // 2))} if len(data) >= 2 else None
    if key == "latency":
        return data[0] == 1 if data else None
    if key == "inear":
        return data[2] == 1 if len(data) >= 3 else None
    if key == "spatial":
        return data[0] == 1 if data else None
    if key == "firmware":
        text = data.decode("ascii", "replace").strip("\0 \r\n")
        return text if re.fullmatch(r"[0-9A-Za-z._-]{1,32}", text) else None
    return None


def command_frames(name, value, state):
    """Translate a request from the shell into (command, payload) writes.

    Returns None for anything unknown or malformed, so nothing is sent."""
    if name == "anc" and isinstance(value, str) and value in ANC:
        return [(CMD_ANC, bytes([1, ANC[value], 0]))]
    if name == "eq" and type(value) is int and value in EQ_PRESETS:
        return [(CMD_EQ, bytes([value, 0]))]
    if name == "bass" and type(value) is int and 0 <= value <= 5:
        # 0 switches it off and keeps the level for next time.
        level = value or (state.get("bass") or {}).get("level", 3)
        return [(CMD_BASS, bytes([1 if value else 0, level * 2]))]
    if type(value) is bool:
        if name == "latency":
            return [(CMD_LATENCY, bytes([1 if value else 2, 0]))]
        if name == "inear":
            return [(CMD_IN_EAR, bytes([1, 1, int(value)]))]
        if name == "spatial":
            return [(CMD_SPATIAL, bytes([int(value), 0]))]
        if name == "ring":
            # Both buds: 2 is left, 3 is right.
            return [(CMD_RING, bytes([bud, int(value)])) for bud in (2, 3)]
    return None


class Buds:
    def __init__(self, sock):
        self.sock = sock
        self.buffer = bytearray()
        self.state = {}
        self.operation = 0
        self.printed = None
        self.ring_until = None

    def send(self, command, payload=b""):
        self.operation = self.operation % 250 + 1
        self.sock.sendall(encode(command, self.operation, payload))
        # The earbuds drop requests that arrive back to back.
        self.pump(0.12)

    def pump(self, seconds):
        """Read whatever arrives within `seconds` and fold it into the state."""
        end = time.monotonic() + seconds
        while True:
            left = end - time.monotonic()
            if left <= 0 or not select.select([self.sock], [], [], left)[0]:
                return
            self.receive()

    def receive(self):
        chunk = self.sock.recv(1024)
        if not chunk:
            raise ConnectionError("earbuds closed the link")
        self.buffer += chunk
        for command, payload in decode(self.buffer):
            key = FIELD.get(command)
            if key:
                value = parse(key, payload)
                if value is not None:
                    self.state[key] = value

    def emit(self):
        line = json.dumps(dict(self.state, ringing=self.ring_until is not None), sort_keys=True)
        if line != self.printed:
            self.printed = line
            print(line, flush=True)

    def refresh(self, keys=GET):
        for key in keys:
            self.send(GET[key])

    def apply(self, name, value):
        frames = command_frames(name, value, self.state)
        if frames is None:
            print("rejected command", file=sys.stderr)
            return
        for command, payload in frames:
            self.send(command, payload)
        if name == "ring":
            self.ring_until = time.monotonic() + RING_SECONDS if value else None
        else:
            self.refresh([name])


def connect(address):
    """Open the control channel: the first one that answers a battery request."""
    for channel in CHANNELS:
        sock = socket.socket(socket.AF_BLUETOOTH, socket.SOCK_STREAM, socket.BTPROTO_RFCOMM)
        sock.settimeout(6)
        try:
            sock.connect((address, channel))
            buds = Buds(sock)
            buds.send(GET["battery"])
            buds.pump(1.5)
            if "battery" in buds.state:
                return buds
        except OSError as error:
            print(f"channel {channel}: {error}", file=sys.stderr)
        sock.close()
        time.sleep(0.2)
    return None


def serve(buds):
    stdin = sys.stdin.fileno()
    pending = b""
    buds.refresh()
    buds.emit()
    next_refresh = time.monotonic() + REFRESH_SECONDS
    while True:
        deadline = min(next_refresh, buds.ring_until or next_refresh)
        ready = select.select([buds.sock, stdin], [], [], max(0, deadline - time.monotonic()))[0]
        if buds.sock in ready:
            buds.receive()
        if stdin in ready:
            chunk = os.read(stdin, 4096)
            if not chunk:
                return
            *lines, pending = (pending + chunk).split(b"\n")
            pending = pending[-4096:]
            for line in lines:
                try:
                    message = json.loads(line)
                    buds.apply(message["set"], message["value"])
                except (ValueError, KeyError, TypeError):
                    print("rejected command", file=sys.stderr)
        now = time.monotonic()
        if buds.ring_until and now >= buds.ring_until:
            buds.apply("ring", False)
        if now >= next_refresh:
            buds.refresh()
            next_refresh = now + REFRESH_SECONDS
        buds.emit()


def main(argv):
    if len(argv) != 2 or not re.fullmatch(r"(?:[0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}", argv[1]):
        print(__doc__, file=sys.stderr)
        return 64
    # The shell stops us with SIGTERM; exit normally so a ringing pair is silenced.
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    buds = connect(argv[1])
    if buds is None:
        print("no control channel answered", file=sys.stderr)
        return 1
    try:
        serve(buds)
    except (ConnectionError, OSError) as error:
        print(error, file=sys.stderr)
        return 1
    finally:
        # Never leave the earbuds ringing behind us.
        if buds.ring_until:
            try:
                buds.apply("ring", False)
            except OSError:
                pass
        buds.sock.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
