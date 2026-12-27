# Road Rager: the plan

Each iteration is a game you can hand to someone. The game stays on `0.x` until it is feature complete. An iteration ships only when its tests and all the older tests pass.

## At a glance

| Version | Name | What a player gets | Where it runs |
|---|---|---|---|
| 0.1 | Unbreakable | Today's game, solid on any screen, with 3 stars to chase | phone, Mac |
| 0.2 | Head to head | 12 stages with a boss each, and races against a friend on the same Wi-Fi or over the internet | phone, Mac, web |
| 0.3 | Billboards | A few calm billboards, products in the story scenes, a link anyone can open, and villains that remember | phone, web |
| 0.4 | Garage | 8 cars that feel different and are hard to earn | phone, web |
| 0.5 | Boss rush | Every boss has its own trick, stages have surprises and small missions | phone, web |
| 0.6 | Alive | Traffic with character, weather, better sound and art | phone, web |
| 0.7 | One more go | Endless run, daily run, missions | phone, web, Play closed test |
| 0.8 | EV vs Gas | Online scores, the team war, challenge links | All |
| 0.9 | Big world | 4 places to drive through, and players make their own roads | All |
| 0.10 | Launch | Play Store release, polished web app | All, iOS if licensed |

**Gameplay first:** stages come early, in 0.2. Bigger world-building waits until the driving and fighting are great.

## Version numbers

`0.2.3.1` reads as iteration 2, feature step 3, debugging build 1. The last number is only for debugging: it goes up with every debugging build and returns to 0 at the next feature step.

- After 0.9 comes 0.10, then 0.11, and so on up to 0.999. There is no 1.0 until the game is feature complete.
- Android's hidden build number only ever goes up, so updates install over the old game and keep saves.
- Antigravity's early builds also used 0.1 to 0.6. Their branches start with `feat/v0.`, the new ones with `feat/0.`.

## Rules for every version

- **Fun first.** One new thing to grin about per version. If a playtest says it is not fun, it is fixed or cut before the next version starts.
- **Scenery stays calm.** Handcrafted 80s/90s look, little text, no clutter, no halo, no ghost car.
- **Offline always works.** The network never blocks a race.
- **Never breaks.** The abuse tests from 0.1 run on every later version.
- **Old versions stay.** One branch per version, old art kept in `assets_history/`.

## The versions

### 0.1 Unbreakable
- Fits phone, tablet and wide browser windows, with the road centred.
- Saves survive corruption, a full disk and a crash mid-write.
- Leaving the app pauses the race. Coming back gives a short countdown.
- Fair damage: one crash can never hit you twice.
- Sounds can overlap, and are ready for the web.
- 3 stars per run: finish, beat the boss, keep 3 hearts.
- A first-race hint that shows drag and double-tap without words.
- **Tests:** save corruption, damage rules, layout at 7 screen sizes, app switching, lag spikes, random-input soak runs, same seed gives same race.

### 0.2 Head to head
- **12 stages** on a coast road map, 37 to 93 seconds each, with their own look, traffic and boss. One star opens the next. (built, 0.2.3)
- **Solid cars, a nitro button under the thumb, and exception handling** that repairs a race instead of crashing. (built, 0.2.3)
- Two players, same road, same traffic, live. You see each other's real car and can shunt it.
- **Same Wi-Fi:** one phone hosts, the other sees it and taps to join. No server and no internet.
- **Internet:** one player gets a 4-letter room code, the other types it. This needs a small relay program on a server.
- Each phone runs its own car and tells the other where it is. Every traffic car has one owner, and whoever hits it becomes the owner.
- Wrecks and empty tanks cost time, not the race. The friend is the boss, so there is no computer boss.
- If a friend drops out, you finish the race alone.
- Phone and Mac first. Browsers join internet races once the web version exists in 0.3. They cannot host or find same-Wi-Fi games.
- **Tests:** two copies of the game race each other automatically with lag, lost messages, a drop-out mid-race, mismatched versions and junk data. Both must agree on the winner and neither may crash. Solo play must be unchanged.

### 0.3 Billboards
- One or two billboards on a road, and now and then a plane towing a banner. The view comes first.
- Product placement in the story scenes is the main place for ads. See "In-world ads".
- Web version on a shareable link. iPhone and iPad players can add it to their home screen, so no Apple licence is needed.
- **Tests:** an ad never covers the road, a car, a pickup or the top bar. Broken, missing or oversized ad art falls back to a house ad. Ads change nothing about a race. The web build loads and plays in Chrome and Safari sizes.

### Agreed on 2026-12-27, nothing past 0.5 for now
- **0.3.3** (out together): potholes stay, the menu moves as one, place and country at the start, goals as picture and number, rage meter, one surprise a road, villains that remember, joke brands per country.
- **0.4.0** the Kalahari (red dunes, meerkats, a dust storm), reached **without a cut**: you drive from the road into the desert while land, light and music change slowly. And season 2, Egypt to Senegal: 8 roads and 3 side trips, with its own colours, music and story.
- **0.4.1** Google sign-in to keep progress on several devices. It stores the Google account number and progress only. A name is optional, anonymous is the default, there is a delete button, and playing without it stays possible.
- **0.5.0** season 3, Senegal to Namibia and back to Cape Town. Built 2026-12-27.

The sections below were written earlier. They follow after 0.5.0 and get new numbers then.

### 0.4 Garage
- The 6 locked cars become real, each with its own shape, handling and one quirk.
- Coins and skill goals, with progress shown on each car.
- **Tests:** every car can be earned and can finish the coast. No car wins far more often than the rest. Old saves upgrade without losing anything.

### 0.5 Boss rush
- Every boss gets its own trick: one drops oil, one hides behind trucks, one brings friends, one rams from behind.
- Stage surprises: a road that narrows, a convoy, a stretch with no charging.
- 3 small missions at a time, such as "win without nitro".
- **Tests:** a bot clears each stage inside a target win rate, and difficulty rises stage by stage. Every boss can be beaten by both teams. Every mission can be done.

### 0.6 Alive
- Ambulances, police and tow trucks join the road. More cars with a personality, like the Hothead.
- Sunset, light rain and fog. Music per place. Full art pass on cars, trees and water.
- **Tests:** screenshots compared against approved ones, 60 fps on the phone at the busiest moment, sound never clips.

### 0.7 One more go
- Endless mode, and a daily run that is the same for everyone.
- Start the Play Store closed test here, because Google wants 12 testers for 14 days before a new personal account can release.
- **Tests:** daily run is identical on phone and web, a one-hour endless run stays stable, the daily run survives changing the phone's clock.

### 0.8 EV vs Gas
- Our own server: scores, team war, daily seed, ad packs.
- Challenge links: a friend races the same road against your time, shown as a gap on the progress bar and not as a ghost car.
- **Tests:** no signal, slow signal, server down and duplicate sends never lose or double a score. Impossible scores are rejected. A challenge replays the same on every device, and expired or edited links fail politely.

### 0.9 Big world
- Coast, Pine Valley, Desert Bridge and Night City, each with its own stages.
- Build a road or a paint job in the game and share it after review. This is the door for young talent, with small bounties.
- **Tests:** every shared road can be finished, bad files cannot crash the game, nothing appears without approval.

### 0.10 Launch
- Play Store release, polished web app, first paying sponsors, and iOS if the licence is there.
- Low-end phone mode, colour-blind and one-hand options, store art.
- **Tests:** the full suite on real devices, a 14-day closed test, crash-free runs above 99.5%.

## In-world ads: how

1. **We own the ad spots.** An "ad pack" is a small file of pictures and dates that ships with the game. No ad company code, no tracking, works offline.
2. **Start with house ads.** Parody brands from our own world, such as a charger company and a V8 oil brand. They are funny even with zero sponsors.
3. **Then sell to real sponsors directly.** Local businesses first. The game counts how often a sign was properly seen, so there is a number to show them.
4. **Ad networks later, if traffic justifies it.** Gadsme has announced an SDK that covers Godot. Its web support is unconfirmed. Anzu offers in-world ads for web games through Playgama. Both need checking with the companies.

Limits: at most one sign on screen, never on the road, never tappable while racing, no pop-ups, no videos.

**Children:** Google has stricter ad rules for apps aimed at children. Plan for now: list the game as 13+, and collect no personal data from anyone.

## How it is tested

| Layer | What it does | When |
|---|---|---|
| Rules | Checks damage, saves, scoring | Every change |
| Abuse | Random input, lag spikes, broken files, app switching | Every change |
| Bot races | Full races, to measure difficulty and fairness | Every change |
| Screenshots | Every screen at phone, tablet and web sizes | Every version |
| Your thumbs | You play on the phone and say what is fun | Every version |

Run everything with `tests/run_all.sh`.
