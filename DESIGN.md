# Game 1: Road Rager

*Modern portrait highway combat racer inspired by **Road Fighter** × **Burnout 3: Takedown** — **Gas vs. Electric** edition.*

## Core Fantasy
Pick your side — **Electric** or **Gas** — tear down sunlit highways, **fill your Boost through risk**, **shunt rival cars into the walls or each other for Takedowns**, playfully roast the other powertrain, and manage your **battery or fuel** without unfair rage-quits.

## Burnout 3: Takedown Mechanics (v0.2 Fighting Core)
- **BOOST Meter (0–100%):** Fills from near-misses (`+18%`), slipstream drafting (`+8%/s`), EV regen, energy pickups (`+20%`), and side-shunts (`+16%`).
  - Activate via thumb **BOOST** button (bottom-right) or `Space` / `Shift` on Mac.
  - **EV (`OVERCLOCK`):** Electric cyan streak, instant top-speed surge.
  - **Gas (`NITRO`):** Roaring orange exhaust blast, brutal shove force.
  - **While Boosting**, any side/rear contact is an empowering high-force slam!
- **Side-Shunt (Whip Ram):** Whip sideways (`|vx| > 155`) into a rival car to slam them laterally across lanes toward the road edge or another car!
- **TAKEDOWN! Moments:** Sending a rival slamming into a **road edge (`WALL SLAM!`)**, into **another car (`CHAIN CRASH!`)**, or wrecking them while **Boosting (`TAKEDOWN!`)** triggers:
  - Crisp **85ms hitstop** micro-freeze + camera punch + arcade spark explosion
  - Instant **+45% Boost refill** + **+8% Energy surge** + **+250 score** (scales with Takedown streak!)
  - Cheeky team roast!
- **Marked Rival Cars:** Opposite-powertrain cars marked with a small flashing chevron aggressively pace you so there's always a juicy target to fight!
## World & Combat Rules (v0.4 — Consistent, Physical, Uncluttered)
1. **5 Hearts (Stage Hull Integrity + Lives Unified):**
   - Clean side-shunts & Boost slams deal damage to rivals at **0 cost** to you.
   - Bad nose-first rear-ends, rear-end hits from fast cars behind you, FSD counter-slams, and Boss lunges cost **`-1 ♥`**.
   - **1 Repair Kit per stage** spawns mid-run (`42–78%`) if damaged (`+2 ♥` + clears tire damage).
2. **3 Potholes → Flat Tire → Self-Inflating Tech + Rear-End Risk:**
   - Hitting 3 cracked potholes blows a tire for `4.5s` (`124 km/h` cap + wheel rim sparks) while a circular self-inflating ring refills it.
   - **Consistent Slow-Speed Rule:** Whenever you drop below `158 km/h`, faster highway cars catch up **from behind** (telegraphed by a pulsing red rear-mirror `▲` chevron at the bottom of that lane). Getting rear-ended costs `-1 ♥`!
3. **Armored FSD Heavies (`CyberWedge` & `IronHog`):**
   - 3-Armor angular stainless wedges. While **FSD Auto-Pilot** is active (pulsing cyan front Lidar cone), they dodge potholes, resist weak bumps, and **auto-counter-shunt** back.
   - **Counterplay:** A hard whip-shunt, Boost slam, or chain-crash **knocks FSD offline** (`FSD OFF!`) and strips armor!
4. **80% Stage Boss (`20% to completion`):**
   - Opposite-powertrain champion (**Apex FSD-X** vs. **V8 Interceptor**) enters with **5 ♥** (same durability as player) and grows smarter/faster as HP drops.
   - Dodges potholes and flashes a `0.55s` red telegraph before lunging sideways — brake-juke to make the Boss self-slam into the wall (`-1 Boss ♥`), or whip/Boost-ram it!

## 0.1 Rules
- **Damage:** after a crash nothing can hurt you for 0.95s. After a scrape only another scrape is ignored, so hugging the wall is not a shield.
- **Stars:** finish, beat the boss, end with 3 or more hearts. The finish line wins the race even if the boss is alive.
- **Pause:** leaving the app pauses. Resuming counts 3-2-1. Android back pauses, then goes home, and only quits from the title.
- **Traffic:** cars brake for the car ahead and never drive through each other.

## 0.2 Two-Player Rules
- **Same road for both:** oil, potholes and pickups come from one shared seed. Each player can take every pickup.
- **Shunts:** a hard side slam costs the friend half a heart, a nitro slam one heart. Both can hit back.
- **Wreck or empty:** about 2 seconds lost, then back with 3 hearts.
- **Close races:** top speeds are nearer than solo (EV 327, gas 341), and the player behind gets up to 16 extra and slow free nitro. Simulated drivers: EV won 30 of 60, the lead changed about 6 times a race. Near-perfect drivers who rarely use nitro favour gas (15 of 16), so watch this in playtests.
- **Pause** stops only you. After 10 seconds of silence the friend counts as gone and you finish alone.
- **Solo scores and stars are not touched** by two-player races. Wins are counted separately.

## 0.1.1 Golden Coast
- Day races start at midday and reach sunset near the finish. Night and Retro keep their own colours.
- One sailboat and three gulls now and then, never over the road.
- The car rolls under a finish banner for 1.5s before the result card. The win is saved first.
- A boss knockout plays in slow motion for 0.9s.

## Signature Twist: Gas vs. Electric
Every car uses original parody branding (IP-safe & funnier!):

### Powertrain Differences (Real Gameplay Feel!)
| Trait | Electric (EV) | Gas (ICE) |
|---|---|---|
| **Launch / Acceleration** | Instant snap torque off the line | Progressive surge with loud shift pops |
| **Top Speed Feel** | Strong mid-band punch, high cruise cap on sport models | Relentless high-end pull |
| **Energy Pickup** | **Fast-Charge Pads** (green lane strips) + **Regen Braking** (releasing/braking refills a trickle!) | **Fuel Cans** (red jerrycans) + **Slipstream Draft** (bonus efficiency behind cars) |
| **Empty-Energy Drama** | "Range Anxiety!" amber pulse + brief limp-mode crawl before stop | Sputter + cough + coast-to-stop |
| **Signature Banter** | *"Silent. Deadly."*, *"Still burning dinosaurs?"*, *"Nice lawnmower exhaust."* | *"Wait for a charger?"*, *"Cold weather hit?"*, *"Hear that? Freedom."* |

### Starter + Hard-Earned Garage (Original Parody Archetypes)
*Only **2 starter cars** (1 EV + 1 Gas) are unlocked on day 1 so players pick a team immediately. Every other car requires genuine skill milestones or hefty earned coins — unlocking one should feel earned!*

| Codename | Team | Inspired Archetype | Unlock Goal (Rough Draft) |
|---|---|---|---|
| **Volt Hatch** *(Starter)* | EV | Affordable compact Chinese EV hatch | Unlocked at start |
| **Pony GT** *(Starter)* | Gas | Classic entry muscle coupe | Unlocked at start |
| **Dolphin Z** | EV | Sleek Chinese city EV sedan | Clear Stage 2 + 25 near-misses |
| **M-Flash 7** | EV | Tech-giant Chinese super-sedan | 1,500 coins + Finish Coast stage with ≥40% battery |
| **Cyber Wedge** | EV | Minimalist American stainless/aero EV | Complete 10 stages (total) + 0 crashes in a stage |
| **Tayk-E** | EV | German electric grand tourer | 3,500 coins + Beat Ghost Rival on Highway & Coast |
| **Stuttgart 9** | Gas | German rear-engine flat-6 classic | 3,500 coins + Hold top speed 20s straight |
| **V10 Scream** | Gas | Exotic naturally-aspirated supercar | Finish all 4 MVP biomes without running dry |

*(Traffic on the road mirrors these exact classes: slow eco-hybrids, lane-wandering luxury sedans, roaring muscle cars, delivery trucks, oil-leaking beaters!)*

## Fixes for Every Original Road Fighter Frustration
1. **Forgiving Collisions:** Light side-brushes = **sparks + camera shake + brief wobble + minor speed drop** (NO instant spin-out wall death!). Hard head-on hits trigger a quick dramatic skid with short recovery invulnerability.
2. **Fair Energy Loop:** Clear, generous spacing of **Charge Pads** (EV) and **Fuel Cans** (Gas), plus smart **dynamic pity boost** if you're below 20% and haven't seen a pickup in a few seconds.
3. **Smooth Steering:** Velocity-damped horizontal follow with subtle tilt animation. Zero jitter or teleporting.
4. **Hazard Telegraphing:** Upcoming oil slicks, potholes, construction cones, and lane-changing rivals flash a crisp **top-edge warning arrow** 1.2s before arrival.
5. **Accessible Stage Progression:** Short **60–75s stages** with distinct biomes (**1. Coastal Highway**, **2. Pine Valley**, **3. Desert Bridge**, **4. Neon Dusk**). Reaching Stage 2 happens fast; chasing 3-star medals & car unlocks provides depth!
6. **Multiplayer Path:**
   - **0.2:** Live two-player races on the same Wi-Fi or over the internet. **0.3:** the same over Bluetooth.
   - **0.8:** Online scores, team war and challenge links. No ghost car.

## Controls Spec (A/B Built-In for Phone Testing)
Both modes live in a one-tap toggle right on the Pause / Settings overlay:
- **Steering (shared):** Left/right drag anywhere on the lower/half screen (relative drag so your thumb never covers the car).
- **Throttle Mode A (`HOLD`):** Press & hold to accelerate; lift thumb to brake (EVs regen while braking!).
- **Throttle Mode B (`DRAG`):** Drag up to accelerate, drag down to brake, neutral band holds cruise.
- **Desktop Dev Controls:** Arrow keys / WASD (Mac quick iteration).

## HUD (Clean & Portrait-First)
- **Left edge:** Slim vertical stage progress bar with player pip, ghost pip, and checkered flag.
- **Top bar:** Score, Speed (`km/h`), Energy (`FUEL` or `BATT %` color-shifted by team), Stage label, Pause button.
- **Floating world juice:** Short comic roast bubbles above overtaken rivals (`"No charger?"` / `"Nice smog!"`), crisp `+50` near-miss pops.

## Visual Style
- **TBD** — reviewing 3 generated previews:
  1. Upgraded Crisp Pixel Art
  2. Clean Stylized 2D Vector / Cel-Shaded
  3. Sunset Arcade Retro-Synth

## MVP Scope (Playable on a phone in 2 Weeks!)
**In MVP:**
- 1 polished biome (Coastal Highway) + seamless speed escalation
- 2 playable starter cars (**Volt Hatch EV** vs **Pony GT Gas**) with real handling + energy differences
- Traffic cars (both EV & Gas) with 3 simple behaviors (cruise, slow truck, telegraphed lane-shifter)
- Oil slicks + road guardrails (forgiving scrape physics!)
- Fuel Cans (Gas) & Charge Pads + Regen (EV)
- Near-miss detection + playful comic roast pop-ups (Gas vs. EV!)
- Control Mode A/B toggle (`HOLD` vs `DRAG`)
- Local save (high score, best time, team preference, coins) — 100% offline
- Local Ghost replay car (race your previous best!)

**Explicitly Out of MVP (Saved for Next Iterations):**
- Full 8-car garage unlock UI & paint jobs (stubbed cleanly after MVP feels awesome)
- Remaining 3 biomes (Pine Valley, Desert Bridge, Neon Dusk)
- Live server sync & global leaderboards (contract ready)
- Real-time multiplayer & sound pack polish
