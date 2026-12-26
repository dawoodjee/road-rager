#!/usr/bin/env python3
"""Road Rager relay: brings two to five games together and passes their packets along.

What a game says first:
  NEW        a room for a friend, answered with CODE and 4 letters
  JOIN CODE  into that room
  LOOK 5     only watch how many are looking (5 is the version of the game's packets)
  ANY 5      race the next person who says the same. Also allowed after LOOK.
  PACK 5     a room for up to five, answered with CODE and 4 letters, then PACK 0
  JOIN CODE 5  into either kind of room. In a room for five the answer is PACK and your number.
Whoever looks or waits hears COUNT looking racing, and says HERE now and then to show that they are still there.

In a room for five everyone hears IN 3 and OUT 3 when number 3 comes and goes. The opener says LOCK when the race starts.
Until then the room closes when the opener leaves (GONE). Each packet starts with one byte: the number it is for, or 255
for everyone. The relay puts the number of the sender there instead.

Plain Python 3.9+, nothing to install.    python3 relay.py --port 47620
It keeps nothing on disk, logs no addresses, and never looks further into a packet than that byte.
Run it behind nginx for wss:// (see README.md in this folder).
"""
import argparse, asyncio, base64, hashlib, secrets, struct, time

LETTERS = "BCDFGHJKLMNPQRSTVWXZ"
MAX_PACKET = 2048
MOST = 5                 # players in one race
ALL = 255
MAX_ROOMS = 500
MAX_CONNECTIONS = 1200
MAX_PER_SECOND = 150     # packets from one player
WAIT_LIMIT = 600         # seconds a code stays open with nobody joining
IDLE_LIMIT = 30          # seconds of silence before a player counts as gone
FRIEND_LIMIT = 180       # the same for a room whose owner is still away sending the link
HERE_LIMIT = 20          # the same for someone who looks for an opponent: nobody should be paired with a sleeping phone
HELLO_LIMIT = 10         # seconds to finish connecting and say NEW or JOIN
GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"

rooms = {}
seekers = {}             # game version -> players waiting for anyone, the longest waiting first
watchers = set()         # everyone who hears the count
racing = 0               # players
connections = 0


class Gone(Exception):
    pass


class Pack:
    def __init__(self, code, version):
        self.code, self.version = code, version
        self.players = {}      # number -> Player
        self.locked = False    # the race is on

    def tell(self, text, but=None):
        for q in list(self.players.values()):
            if q is not but:
                q.say(text)

    def add(self, p):
        p.number = next(n for n in range(MOST) if n not in self.players)
        p.pack = self
        self.tell(f"IN {p.number}")
        self.players[p.number] = p
        p.say(f"PACK {p.number}")
        for n in sorted(self.players):
            if n != p.number:
                p.say(f"IN {n}")

    def lock(self):
        global racing
        if not self.locked:
            self.locked = True
            racing += len(self.players)
            if rooms.get(self.code) is self:
                del rooms[self.code]

    def remove(self, p):
        global racing
        if self.players.get(p.number) is not p:
            return
        del self.players[p.number]
        p.pack = None
        if self.locked:
            racing -= 1
        if p.number == 0 and not self.locked:
            if rooms.get(self.code) is self:
                del rooms[self.code]
            self.tell("GONE")
            for q in self.players.values():
                q.pack = None
            self.players = {}
        else:
            self.tell(f"OUT {p.number}")

    def carry(self, p, data):
        if len(data) < 2:
            return
        packet = bytes([p.number]) + data[1:]
        for q in list(self.players.values()) if data[0] == ALL else [self.players.get(data[0])]:
            if q is not None and q is not p and q.w.transport.get_write_buffer_size() < 65536:
                q.frame(2, packet)


class Player:
    def __init__(self, reader, writer):
        self.r, self.w = reader, writer
        self.other = None
        self.pack, self.number = None, 0
        self.window, self.count = 0.0, 0
        self.friendly = False  # in a room with a code
        self.spoke = False   # sent something since being paired
        self.version = None  # waiting for anyone with this version

    async def handshake(self):
        head = await self.r.readuntil(b"\r\n\r\n")
        fields = {}
        for line in head.decode("latin-1").split("\r\n")[1:]:
            k, _, v = line.partition(":")
            fields[k.strip().lower()] = v.strip()
        key = fields.get("sec-websocket-key")
        if not key or fields.get("upgrade", "").lower() != "websocket":
            self.w.write(b"HTTP/1.1 200 OK\r\nContent-Length: 17\r\nConnection: close\r\n\r\nRoad Rager relay\n")
            raise Gone
        accept = base64.b64encode(hashlib.sha1((key + GUID).encode()).digest()).decode()
        self.w.write(("HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\n"
                      f"Connection: Upgrade\r\nSec-WebSocket-Accept: {accept}\r\n\r\n").encode())

    def frame(self, op, data):
        if self.w.is_closing():
            return
        n = len(data)
        head = bytes([0x80 | op, n]) if n < 126 else bytes([0x80 | op, 126]) + struct.pack(">H", n)
        self.w.write(head + data)

    def say(self, text):
        self.frame(1, text.encode())

    async def packet(self):
        """Next whole text or binary message as (op, data). Small games never split messages, so neither may anyone."""
        while True:
            a, b = await self.r.readexactly(2)
            op, n = a & 15, b & 127
            if not a & 0x80 or not b & 0x80 or a & 0x70:
                raise Gone
            if n == 126:
                n = struct.unpack(">H", await self.r.readexactly(2))[0]
            if n > MAX_PACKET:
                raise Gone
            mask = await self.r.readexactly(4)
            raw = await self.r.readexactly(n)
            data = bytes(c ^ mask[i & 3] for i, c in enumerate(raw))
            now = time.monotonic()
            if now - self.window > 1.0:
                self.window, self.count = now, 0
            self.count += 1
            if self.count > MAX_PER_SECOND or op == 8:
                raise Gone
            if op == 9:
                self.frame(10, data)
            elif op in (1, 2):
                return op, data


def pair(host, guest, roles=False):
    global racing
    host.other, guest.other = guest, host
    racing += 2
    for one, role in ((host, " HOST"), (guest, " GUEST")):
        watchers.discard(one)
        one.say("PEER" + (role if roles else ""))


def stop_seeking(p):
    if p.version is not None:
        line = seekers.get(p.version, [])
        if p in line:
            line.remove(p)
        if not line:
            seekers.pop(p.version, None)
        p.version = None


def seek(p, version):
    """Pairs p with whoever waits longest, or lets p wait."""
    stop_seeking(p)
    line = seekers.setdefault(version, [])
    while line:
        host = line.pop(0)
        host.version = None
        if not host.w.is_closing():
            if not line:
                seekers.pop(version, None)
            pair(host, p, True)
            return
    line.append(p)
    p.version = version


def patience(p):
    if p in watchers:
        return HERE_LIMIT
    if p.pack is not None:
        return IDLE_LIMIT if p.pack.locked else FRIEND_LIMIT
    return FRIEND_LIMIT if p.friendly and not p.spoke else IDLE_LIMIT


def version_of(words):
    if len(words) != 2 or not words[1].isdigit() or len(words[1]) > 4:
        raise Gone
    return int(words[1])


def count_text():
    return "COUNT %d %d" % (sum(len(line) for line in seekers.values()), racing)


async def tell_counts():
    """Once a second at most, and only when something changed."""
    last = ""
    while True:
        await asyncio.sleep(1.0)
        now = count_text()
        if now != last:
            last = now
            for p in list(watchers):
                if p.w.transport.get_write_buffer_size() < 4096:
                    p.say(now)


async def play(p):
    global racing
    code = None
    try:
        await asyncio.wait_for(p.handshake(), HELLO_LIMIT)
        op, data = await asyncio.wait_for(p.packet(), HELLO_LIMIT)
        words = data.decode("ascii", "replace").split()
        if op != 1 or not words:
            raise Gone
        if words[0] in ("NEW", "PACK"):
            version = version_of(words) if words[0] == "PACK" else 0
            if len(rooms) >= MAX_ROOMS:
                p.say("BUSY")
                await asyncio.sleep(1.0)
                raise Gone
            while code is None or code in rooms:
                code = "".join(secrets.choice(LETTERS) for _ in range(4))
            rooms[code] = p if words[0] == "NEW" else Pack(code, version)
            p.say("CODE " + code)
            if words[0] == "PACK":
                rooms[code].add(p)
        elif words[0] == "JOIN" and len(words) == 3 and isinstance(rooms.get(words[1]), Pack):
            pack = rooms[words[1]]
            if version_of(words[1:]) != pack.version or len(pack.players) >= MOST:
                p.say("OTHER" if version_of(words[1:]) != pack.version else "FULL")
                await asyncio.sleep(1.0)
                raise Gone
            pack.add(p)
        elif words[0] == "JOIN" and len(words) in (2, 3) and isinstance(rooms.get(words[1]), Player):
            host = rooms.pop(words[1])
            host.friendly = p.friendly = True
            pair(host, p)
        elif words[0] in ("LOOK", "ANY"):
            version = version_of(words)
            watchers.add(p)
            p.say(count_text())
            if words[0] == "ANY":
                seek(p, version)
        else:
            await asyncio.sleep(1.0)  # makes guessing codes slow
            p.say("NOROOM")
            await asyncio.sleep(1.0)  # let the answer arrive before hanging up
            raise Gone
        started = time.monotonic()
        reading = asyncio.ensure_future(p.packet())
        try:
            while True:
                done, _ = await asyncio.wait({reading}, timeout=patience(p))
                if not done:
                    if p.other is not None or p.pack is not None or p in watchers or time.monotonic() - started > WAIT_LIMIT:
                        raise Gone
                    continue
                op, data = reading.result()
                if op == 1 and p in watchers and data.startswith(b"ANY "):
                    if p.version is None:
                        seek(p, version_of(data.decode("ascii", "replace").split()))
                elif p in watchers and time.monotonic() - started > WAIT_LIMIT:
                    raise Gone
                if p.pack is not None and op == 1 and p.number == 0 and data == b"LOCK":
                    p.pack.lock()
                elif p.pack is not None and op == 1 and p.number == 0 and data[:5] == b"DROP " and data[5:].isdigit():
                    away = p.pack.players.get(int(data[5:]))
                    if away is not None and away is not p:
                        p.pack.remove(away)
                        away.say("GONE")
                elif p.pack is not None and op == 2:
                    p.pack.carry(p, data)
                elif op == 2 and p.other is not None:
                    p.spoke = True
                    if p.other.w.transport.get_write_buffer_size() < 65536:
                        p.other.frame(2, data)
                reading = asyncio.ensure_future(p.packet())
        finally:
            reading.cancel()
    except (Gone, asyncio.IncompleteReadError, asyncio.LimitOverrunError, asyncio.TimeoutError, OSError, ValueError):
        pass
    finally:
        if code is not None and rooms.get(code) is p:
            del rooms[code]
        stop_seeking(p)
        watchers.discard(p)
        if p.pack is not None:
            p.pack.remove(p)
        if p.other is not None:
            racing -= 2
            p.other.say("GONE")
            p.other.other = None
            p.other = None


async def serve(reader, writer):
    global connections
    connections += 1
    try:
        if connections <= MAX_CONNECTIONS:
            await play(Player(reader, writer))
    finally:
        connections -= 1
        try:
            if writer.can_write_eof():
                await asyncio.wait_for(writer.drain(), 2)
            writer.close()
        except (OSError, asyncio.TimeoutError):
            pass


async def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--host", default="127.0.0.1", help="stay on 127.0.0.1 when nginx is in front")
    ap.add_argument("--port", type=int, default=47620)
    a = ap.parse_args()
    server = await asyncio.start_server(serve, a.host, a.port, limit=8192)
    print(f"relay on {a.host}:{a.port}", flush=True)
    counting = asyncio.ensure_future(tell_counts())  # kept in a name, or Python may throw it away
    async with server:
        await server.serve_forever()


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except KeyboardInterrupt:
        pass
