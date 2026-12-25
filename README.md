# Road Rager

A portrait highway combat racer in the spirit of late-80s arcades. Pick electric or gas, shunt rivals off the road, beat the boss and roll over the line at sunset.

![Midday drive, boss knockout, sunset finish](media/drive.gif)

Made with Godot 4.8. Everything you see and hear is drawn and generated in code.

- **Play:** `godot --path .`
- **Drive:** drag to steer, speed up and brake. Double-tap for nitro. On a keyboard: arrows or WASD, Space for nitro, P to pause, V for time of day.
- **Two players:** open 2P on two devices on the same Wi-Fi. Internet races use the small relay in [server](server/README.md).
- **Test:** `tests/run_all.sh`

Where it is going: [ROADMAP.md](ROADMAP.md). How it plays: [DESIGN.md](DESIGN.md).

Early version. It has been tested mostly by automatic players, so expect rough edges.

The bends of the African roads are worked out from road shapes in OpenStreetMap, © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright).
