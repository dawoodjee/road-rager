"""Rude visitors must not take the relay down. Prints RESULT like the other suites."""
import os, socket, subprocess, sys, time
PORT = 47795
here = os.path.dirname(os.path.abspath(__file__))
relay = subprocess.Popen([sys.executable, os.path.join(here, "../server/relay.py"), "--port", str(PORT)], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
checks = fails = 0
def ok(c, what):
    global checks, fails
    checks += 1
    if not c:
        fails += 1; print("FAIL ", what)
def dial(shake=True):
    s = socket.create_connection(("127.0.0.1", PORT), 3); s.settimeout(3)
    if shake:
        s.sendall(b"GET / HTTP/1.1\r\nUpgrade: websocket\r\nSec-WebSocket-Key: YWJj\r\n\r\n")
        got = b""
        while b"\r\n\r\n" not in got: got += s.recv(1)
    return s
def frame(op, data): # masked with zeros
    n = len(data)
    return bytes([0x80 | op, 0x80 | n] if n < 126 else [0x80 | op, 0x80 | 126, n >> 8, n & 255]) + b"\0\0\0\0" + data
def read(s):
    def take(n):
        out = b""
        while len(out) < n:
            c = s.recv(n - len(out))
            if not c: return out
            out += c
        return out
    h = take(2)
    if len(h) < 2: return None
    n = h[1]
    if n == 126: n = int.from_bytes(take(2), "big")
    return take(n)
try:
    ok(relay.stdout.readline().startswith("relay on"), "starts up")
    host = dial(); host.sendall(frame(1, b"NEW")); code = read(host)[5:]
    ok(len(code) == 4, "gives a code")
    for junk in [b"\0" * 50, os.urandom(3000), b"GET / HTTP/1.1\r\n\r\n", b"x" * 20000]:
        s = dial(False)
        try: s.sendall(junk)
        except OSError: pass
        s.close()
    for bad in [frame(1, b"\xff\xfe"), frame(1, b""), frame(1, b"JOIN"), frame(2, b"NEW"), b"\x81\xff" + b"\x7f" * 12, os.urandom(200), frame(8, b"")]:
        s = dial(); s.sendall(bad); s.close()
    guest = dial(); guest.sendall(frame(1, b"JOIN " + code))
    ok(read(guest) == b"PEER" and read(host) == b"PEER", "still pairs players after junk")
    third = dial(); third.sendall(frame(1, b"JOIN " + code))
    ok(read(third) == b"NOROOM", "a full room is closed to others")
    for size in [1, 125, 126, 400, 2048]:
        data = os.urandom(size); guest.sendall(frame(2, data))
        ok(read(host) == data, "passes %d bytes unchanged" % size)
    host.sendall(frame(2, b"z" * 2049))
    ok(read(guest) == b"GONE", "an oversized packet ends that game only")
    flood = dial(); flood.sendall(frame(1, b"NEW")); read(flood)
    try:
        flood.sendall(frame(2, b"a") * 400); cut = read(flood) is None
    except OSError: cut = True
    ok(cut, "a flood is cut off")
    again = dial(); again.sendall(frame(1, b"NEW"))
    ok(read(again).startswith(b"CODE "), "relay still works at the end")
finally:
    relay.terminate(); err = relay.communicate()[1]
ok("Traceback" not in err, "no crash in the relay log: " + err[-600:])
print("RESULT relay/0: %d checks, %d failed" % (checks, fails))
sys.exit(1 if fails else 0)
