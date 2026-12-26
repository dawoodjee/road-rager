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
    # A friend's link: the owner may be away in the chat app when you arrive
    away = dial(); away.sendall(frame(1, b"NEW")); room = read(away)[5:]
    keen = dial(); keen.sendall(frame(1, b"JOIN " + room)); read(keen)
    keen.sendall(frame(2, b"hi"))
    ok(read(away) == b"PEER" and read(away) == b"hi", "what a friend says waits for you")
    away.close(); keen.close(); time.sleep(0.3)
    # Anyone: the count, two versions of the game, and people who vanish
    def until(s, start): # skips the counts in between
        for _ in range(12):
            got = read(s)
            if got is None or got.startswith(start): return got
    look = dial(); look.sendall(frame(1, b"LOOK 5"))
    ok(read(look) == b"COUNT 0 2", "a watcher hears the count")
    one = dial(); one.sendall(frame(1, b"ANY 5"))
    ok(until(look, b"COUNT 1") == b"COUNT 1 2", "and that someone is looking")
    old = dial(); old.sendall(frame(1, b"ANY 4"))
    ok(until(look, b"COUNT 2") == b"COUNT 2 2", "another version waits apart")
    ghost = dial(); ghost.sendall(frame(1, b"ANY 7")); ghost.close()
    late = dial(); late.sendall(frame(1, b"ANY 7"))
    look.sendall(frame(1, b"ANY 5"))
    ok(until(one, b"PEER") == b"PEER HOST" and until(look, b"PEER") == b"PEER GUEST", "a watcher can join in, and each knows who is host")
    look.sendall(frame(2, b"hello"))
    ok(until(one, b"hello") == b"hello", "their packets pass")
    one.close()
    ok(until(look, b"GONE") == b"GONE", "leaving is noticed")
    late2 = dial(); late2.sendall(frame(1, b"ANY 7"))
    ok(until(late, b"PEER") == b"PEER HOST" and until(late2, b"PEER") == b"PEER GUEST", "nobody is paired with someone who left")
    for bad in [b"ANY", b"ANY x", b"ANY -1", b"ANY 99999", b"LOOK 5 5", b"ANY 5 5"]:
        s = dial(); s.sendall(frame(1, bad)); ok(read(s) is None, "refuses " + bad.decode())
    twice = dial(); twice.sendall(frame(1, b"ANY 9")); twice.sendall(frame(1, b"ANY 9")); time.sleep(1.3)
    end = dial(); end.sendall(frame(1, b"ANY 9"))
    ok(until(twice, b"PEER") == b"PEER HOST" and until(end, b"PEER") == b"PEER GUEST", "asking twice does not pair you with yourself")
    pairs = []
    for i in range(40):
        s = dial(); s.sendall(frame(1, b"ANY 6")); pairs.append(s)
    roles = [until(s, b"PEER") for s in pairs]
    ok(roles.count(b"PEER HOST") == 20 and roles.count(b"PEER GUEST") == 20, "forty people make twenty races")
    for s in pairs: s.close()
    # Rooms for up to five
    five = [dial()]; five[0].sendall(frame(1, b"PACK 5")); room = read(five[0])[5:]
    ok(len(room) == 4 and read(five[0]) == b"PACK 0", "a room for five gives a code")
    old = dial(); old.sendall(frame(1, b"JOIN " + room)); ok(read(old) == b"NOROOM", "a game that does not know such rooms stays out")
    old = dial(); old.sendall(frame(1, b"JOIN " + room + b" 4")); ok(read(old) == b"OTHER", "so does another version")
    for i in range(1, 5):
        s = dial(); s.sendall(frame(1, b"JOIN " + room + b" 5")); five.append(s)
        ok(read(s) == b"PACK %d" % i and [read(s) for _ in range(i)] == [b"IN %d" % k for k in range(i)], "number %d gets in and hears who is there" % i)
        ok(all(read(q) == b"IN %d" % i for q in five[:i]), "and the others hear it")
    six = dial(); six.sendall(frame(1, b"JOIN " + room + b" 5")); ok(read(six) == b"FULL", "five is the most")
    five[2].sendall(frame(2, b"\xffhey"))
    ok(all(read(five[k]) == b"\x02hey" for k in (0, 1, 3, 4)), "one packet reaches everyone else, with the number of the sender")
    five[3].sendall(frame(2, b"\x01you")); five[3].sendall(frame(2, b"\x03me")); five[3].sendall(frame(2, b"\x09no")); five[3].sendall(frame(2, b"\xff")); five[3].sendall(frame(2, b"\xffend"))
    ok(read(five[1]) == b"\x03you" and read(five[1]) == b"\x03end" and read(five[0]) == b"\x03end", "or only the one it is for")
    five[2].close()
    ok([read(five[k]) for k in (0, 4)] == [b"OUT 2"] + [b"\x03end"] and read(five[4]) == b"OUT 2" and read(five[1]) == b"OUT 2" and read(five[3]) == b"OUT 2", "leaving is told")
    s = dial(); s.sendall(frame(1, b"JOIN " + room + b" 5")); ok(read(s) == b"PACK 2", "the free number is given out again"); five[2] = s
    for _ in range(4): read(s)
    for k in (0, 1, 3, 4): read(five[k])
    five[1].sendall(frame(1, b"LOCK")); five[1].sendall(frame(1, b"DROP 3"))
    five[0].sendall(frame(1, b"DROP 3")); ok(read(five[3]) == b"GONE" and read(five[1]) == b"OUT 3", "only the opener can send someone out")
    five[0].sendall(frame(1, b"LOCK")); time.sleep(0.2)
    s = dial(); s.sendall(frame(1, b"JOIN " + room + b" 5")); ok(read(s) == b"NOROOM", "nobody joins once the race is on")
    five[0].close()
    for k in (2, 4): read(five[k])
    ok(all(read(five[k]) == b"OUT 0" for k in (1, 2, 4)), "the opener leaves a race and the others stay")
    five[4].sendall(frame(2, b"\xffgo")); ok(read(five[1]) == b"\x04go", "and can still talk")
    a = dial(); a.sendall(frame(1, b"PACK 5")); room = read(a)[5:]; b = dial(); b.sendall(frame(1, b"JOIN " + room + b" 5")); read(b); read(b); a.close()
    ok(read(b) == b"GONE", "a lobby closes with its opener")
    pal = dial(); pal.sendall(frame(1, b"NEW")); room = read(pal)[5:]; b = dial(); b.sendall(frame(1, b"JOIN " + room + b" 5"))
    ok(read(b) == b"PEER" and read(pal) == b"PEER", "a room for two takes both kinds of asking")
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
