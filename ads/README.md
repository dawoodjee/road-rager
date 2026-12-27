# The ad pack

Every sign in the game comes from `pack.json` and the pictures beside it. To change an ad, change its picture.

| kind | where | size in the game | picture |
|---|---|---|---|
| `board` | beside the road | 64 x 53 | 204 x 168 |
| `poster` | beside the road, artists and musicians | 54 x 71 | 168 x 222 |
| `banner` | pulled by a small plane, now and then | 130 x 14 | 390 x 42 |
| `product` | in a story scene, see below | 48 x 64 | 144 x 192 PNG, see-through around it |
| `screen` | cities, on houses and beside the road | 52 x 72 | 156 x 216 for one frame |

- `id`: short name, used for the count of how often it was seen.
- `in`: optional list of countries, written as on the road (`["KENYA", "EGYPT"]`). Boards and screens show the ads of their own country first. Without `in` an ad belongs to no country: it hangs in the lessons and in New York, and artists and planes go everywhere.
- `from`, `until`: optional dates like `2027-01-31`.
- `frames`: for a moving screen, how many pictures stand side by side in the file.
- PNG, WebP or JPG, at most 1024 dots on a side. A missing, broken or stretched picture is replaced by a joke ad.
- At most 60 ads. One line of text at most, or nobody can read it in passing.

A `product` stands in one of the ten story scenes, as part of the story: `lab` (drinks machine), `home` (breakfast table), `city` (big screen), `tower` (beach kiosk), `cafe` (table), `goats` (tea stall), `island` (small billboard, never on the page about Gorée), `toll` (sold between the cars), `moon` (cool box), `dinner` (table). `scene` says which, `name` is written on the prop, at most 14 letters. To place a sponsor, add a line below the joke with the same `scene`: the last one wins, and its `from` and `until` dates are kept.

The road stays calm: one or two signs on a whole road (`GAP` in `signs.gd`), nothing on cars or props. The main place for products is in the story scenes.

The country ads wink at brands people there grew up with (chicken, chutney, phone money, tea). The names and drawings are our own: never use a real name, logo, slogan or packet design, and say nothing about the real company.

The joke ads are painted by `tools/draw_ads.gd`. The count stays on the player's device (`signs_seen` in the save) and is sent nowhere.
