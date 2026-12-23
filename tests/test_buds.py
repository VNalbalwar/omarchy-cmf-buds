"""Protocol tests. The frames are captures from CMF Buds 2 Plus, firmware 1.0.1.54."""
import pathlib
import subprocess
import sys
import unittest

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))
import buds  # noqa: E402

BATTERY = bytes.fromhex("556001074005000302025a035ad377")
ANC = bytes.fromhex("5560011e40060004010500020400e07a")


class Frames(unittest.TestCase):
    def test_encode_round_trip(self):
        frame = buds.encode(0xC007, 1, b"\x01\x02")
        self.assertEqual(buds.decode(bytearray(frame)), [(0xC007, b"\x01\x02")])

    def test_captures_decode(self):
        frames = buds.decode(bytearray(BATTERY + ANC))
        self.assertEqual([c for c, _ in frames], [0x4007, 0x401E])
        self.assertEqual(buds.parse("battery", frames[0][1])["left"], {"level": 90, "charging": False})
        self.assertEqual(buds.parse("anc", frames[1][1]), "off")

    def test_split_and_noisy_stream(self):
        stream = bytearray(b"\x00\x55junk" + BATTERY[:6])
        self.assertEqual(buds.decode(stream), [])
        stream += BATTERY[6:]
        self.assertEqual(len(buds.decode(stream)), 1)

    def test_bad_checksum_is_dropped(self):
        broken = BATTERY[:-1] + bytes([BATTERY[-1] ^ 1])
        self.assertEqual(buds.decode(bytearray(broken + ANC))[0][0], 0x401E)


class Payloads(unittest.TestCase):
    def test_values(self):
        self.assertEqual(buds.parse("bass", b"\x01\x08"), {"on": True, "level": 4})
        self.assertFalse(buds.parse("latency", b"\x02"))
        self.assertTrue(buds.parse("inear", b"\x01\x01\x01"))
        self.assertEqual(buds.parse("eq", b"\x03"), 3)

    def test_nonsense_is_refused(self):
        for key in buds.GET:
            self.assertIn(buds.parse(key, b""), (None, ""), key)
        self.assertIsNone(buds.parse("firmware", b"<img src=x>"))
        self.assertEqual(buds.parse("battery", b"\x09\x02\xff"), {})


class Commands(unittest.TestCase):
    def test_writes(self):
        self.assertEqual(buds.command_frames("anc", "high", {}), [(buds.CMD_ANC, b"\x01\x01\x00")])
        self.assertEqual(buds.command_frames("bass", 0, {"bass": {"level": 4}}), [(buds.CMD_BASS, b"\x00\x08")])
        self.assertEqual(len(buds.command_frames("ring", True, {})), 2)

    def test_bad_input_sends_nothing(self):
        for name, value in [("anc", "loud"), ("anc", []), ("eq", 9), ("eq", True), ("bass", 6),
                            ("latency", 1), ("ring", "yes"), ("reboot", True)]:
            self.assertIsNone(buds.command_frames(name, value, {}), (name, value))


class Shutdown(unittest.TestCase):
    def test_terminate_silences_a_ringing_pair(self):
        """The shell stops the helper with SIGTERM, possibly mid-ring."""
        script = """
import os, socket, sys
sys.path.insert(0, sys.argv[1])
import buds
ours, theirs = socket.socketpair()
def connect(address):
    pair = buds.Buds(ours)
    pair.refresh = lambda keys=(): None
    pair.apply("ring", True)
    theirs.recv(4096)
    return pair
def serve(pair):
    os.kill(os.getpid(), 15)
    buds.time.sleep(5)
buds.connect, buds.serve = connect, serve
try:
    buds.main(["buds", "AA:BB:CC:DD:EE:FF"])
finally:
    sys.stdout.buffer.write(theirs.recv(4096))
"""
        root = str(pathlib.Path(buds.__file__).parent)
        out = subprocess.run([sys.executable, "-c", script, root], capture_output=True, timeout=20).stdout
        self.assertEqual(buds.decode(bytearray(out)), [(buds.CMD_RING, b"\x02\x00"), (buds.CMD_RING, b"\x03\x00")])


if __name__ == "__main__":
    unittest.main()
