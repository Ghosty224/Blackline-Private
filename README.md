<p align="center">
  <img src="scripts/media/paradise_taxi_icon.png" width="128" alt="Blackline Private app icon">
</p>

<h1 align="center">Blackline Private</h1>
<p align="center"><strong>Private Chauffeur Service for GTA VI Recompiled</strong></p>
<p align="center">
  <img alt="Version 1.2.0" src="https://img.shields.io/badge/version-1.2.0-BA995C">
  <a href="https://github.com/letilav0/VISE/releases/latest"><img alt="VISE 0.6.0+" src="https://img.shields.io/badge/VISE-0.6.0%2B-343B48"></a>
  <a href="LICENSE"><img alt="MIT license" src="https://img.shields.io/badge/license-MIT-343B48"></a>
</p>

<img width="2559" height="1439" alt="image" src="https://github.com/user-attachments/assets/13a35d32-62c0-436c-9e29-e2ab3c4c5180" />

Blackline Private brings a private chauffeur job to GTA VI Recompiled. Go online through a dedicated in-game phone app, accept passenger bookings and earn money by driving customers to their destinations across Leonida.

The app is designed to feel like part of the game's world, with a dark charcoal and gold dashboard, a circular phone icon and its own startup animation. The original RydeMe app remains untouched.

## Features

- Dedicated Blackline Private phone app with native-style keyboard and controller navigation.
- Start or end a driver shift from your phone; use a suitable road vehicle with a free passenger seat.
- Incoming ride offers, NPC pickups and drop-offs, passenger dialogue and reactions.
- 2,280 pickup and drop-off data points, including homes and businesses.
- Native GPS guidance and map markers.
- Short, medium, long and executive journeys, with planned routes of up to 12 miles.
- Random base fares, distance-based earnings and up to $4,000 per completed trip, including tips.
- Passenger ratings from one to five stars, based on driving comfort and journey performance.
- Payments to your BuckMe account, with cash as a fallback when no account is available.
- Daily earnings, lifetime totals, average rating and recent trip history stored with your story save.
- Configurable fares, journey ranges, UI brightness and startup animation.

## Requirements

- GTA VI Recompiled, game build **1.0.2.1** (Windows; developed for VODKA).
- Official [VISE 0.6.0 or newer compatible version](https://github.com/letilav0/VISE/releases/latest), including its Luau script loader and shared SDK libraries.

No modified VISE DLLs, separate ViceHook installation or compilation are required for Blackline Private. Other mods may have their own requirements. Other game builds and runners have not been verified.

## Installation

1. Install VISE following its [official installation instructions](https://github.com/letilav0/VISE#install-30-seconds).
2. Download the Blackline Private release ZIP from this repository's Releases page.
3. Close the game and back up your `scripts` directory and story save.
4. Extract the ZIP and copy its `scripts` folder into your runner directory (for VODKA, the folder containing `vodka.exe`). Merge the folder and replace older Blackline/Paradise Taxi files when prompted. Keep VISE's existing shared libraries.
5. Disable older RydeMe Driver, OberDriver or duplicate taxi-job scripts/ASIs to avoid conflicts.
6. Launch the game, load a story save and open your phone. Select **Blackline Private**.

Your installation should look like this (only relevant mod files are shown):

```text
vodka/
├── vodka.exe
├── vise.ini
└── scripts/
    ├── paradise_taxi_driver.luau
    ├── lib/
    │   ├── blackline_config.luau
    │   └── paradise_taxi_*.luau
    └── media/
        └── paradise_taxi_*.png
```

The `paradise_taxi_*` filenames are intentional. They preserve compatibility with earlier Paradise Taxi installations and saved statistics. Do not rename or duplicate them.

## How to play

1. Sit in the driver's seat of a suitable vehicle with an available passenger seat.
2. Open the in-game phone and select **Blackline Private**.
3. Select **Start Shift**, then close the phone.
4. Wait for a ride offer. Accept or decline using the on-screen game prompts. An unanswered offer is accepted automatically after its countdown.
5. Follow the GPS to the pickup, stop beside the passenger and let them board.
6. Drive to the destination and stop for the passenger to exit. Your fare, tip and rating are calculated after completion.
7. Continue accepting jobs, or open the app and select **End Shift** when you are finished.

Use the game's normal phone Accept and Back controls (including controller A/B where applicable). Save your story progress normally to retain your earnings and statistics. A shift can also end if you leave the vehicle for too long, start a mission, switch protagonist or load another save.

## Journey distances

| Journey | Planned distance | Request weight |
| --- | --- | ---: |
| Short | 0.5–2 miles | 35% |
| Medium | 2–4 miles | 35% |
| Long | 4–7 miles | 20% |
| Executive | 7–12 miles | 10% |

The weights describe the shuffled request deck, not a guarantee of completed-job distribution. Actual availability depends on suitable routes and passengers. Pickup distance is additional. When the native road planner is unavailable, a straight-line fallback is used, so actual driven distance can differ from the planned range.

## Fares and passenger ratings

| Payment | Default |
| --- | ---: |
| Random base fare | $200–$1,000 |
| Per planned mile | $185 |
| Per estimated minute | $0.30 |
| Maximum total payout (including tip) | **$4,000** |

Fare calculations use the planned route and estimated time, so detours or deliberately slow driving do not increase the fare.

Passengers rate your driving based on speed, harsh braking, vehicle damage and excessive journey duration. The speed check is a fixed heuristic, not the actual speed limit of each road.

| Rating | Tip |
| --- | ---: |
| 1 star | 0% |
| 2 stars | 0% |
| 3 stars | 5% |
| 4 stars | 12% |
| 5 stars | 25% |

Tips are subject to the same $4,000 total payout cap.

## Configuration

Open [`scripts/lib/blackline_config.luau`](scripts/lib/blackline_config.luau) to adjust fares and journey distances. The default payment fields are:

```lua
base_min = 200,
base_max = 1000,
per_mile = 185,
per_estimated_minute = 0.30,
max_payout = 4000,
```

The same file contains the minimum/maximum planned route distance and `ride_bands`. Route distances are stored in metres (1 mile = 1609.344 metres); the default deck has 20 cards. Update the route bounds together with the bands if changing journey lengths.

| File in `scripts/lib/` | Purpose |
| --- | --- |
| `blackline_config.luau` | Fares, payout ceiling and journey ranges |
| `paradise_taxi_rating.luau` | Rating calculation and tip percentages |
| `paradise_taxi_pay.luau` | Speed and braking thresholds |
| `paradise_taxi_theme.luau` | UI brightness (default `0.80`) |
| `paradise_taxi_intro.luau` | Startup splash toggle and duration (default `0.65` seconds) |

End your shift and close the phone before changing settings. Restart the game to ensure all changes are applied. Configuration is Luau-based; an INI file is not required or provided.

## Troubleshooting

- **App missing:** check all phone app pages, confirm that `scripts` was merged correctly and check `vise.log` for app registration or picture loading errors. Restart the game to clear the picture cache. Blackline uses five picture slots; other mods may exhaust VISE's shared picture registry.
- **Blank or flickering screen:** verify VISE's per-frame ticking (`game_tick=frame` and `tick_hz=60` in `vise.ini`) and avoid running another mod that clones Settings at the same time.
- **No jobs or passengers:** make sure you are in a suitable vehicle, outside a mission, and have closed the phone after starting a shift. Some cars have inaccessible passenger seats and some areas lack suitable passengers/routes.
- **Reporting an issue:** include your game build, VISE version, Blackline version, reproduction steps and relevant lines from `vise.log`.

## Uninstall

Close the game and delete `scripts/paradise_taxi_driver.luau`, `scripts/lib/blackline_config.luau`, the `scripts/lib/paradise_taxi_*.luau` modules and `scripts/media/paradise_taxi_*.png` assets. Keep VISE's shared libraries and any shared font licence file. Saved statistics remain in the story save. Back up the save before uninstalling or downgrading.

## Compatibility and development status

Blackline Private is intended for offline single-player. V1.2.0 has passed static script validation and offline fare-cap checks (see [VALIDATION.txt](VALIDATION.txt)). Long-distance routing, native payouts and compatibility with other mods are still subject to in-game testing; support for every runner or newer VISE release is not guaranteed.

## Credits and licence

- Based on [OberDriver](https://github.com/armaku-mods/OberDriver) by Armaku. The original MIT copyright and licence are retained in [LICENSE](LICENSE).
- Native phone drawing technique credited to Sylvester404's [VICEHUSTLING](https://github.com/Sylvester404/VICEHUSTLING).
- Powered by [VISE](https://github.com/letilav0/VISE) by letilav0.
- The Inter typeface by [The Inter Project Authors](https://github.com/rsms/inter) is used in the glyph atlas under the SIL Open Font License 1.1; see [Inter-LICENSE.txt](scripts/media/Inter-LICENSE.txt).
- Blackline Private is a fictional fan-made company. This is an unofficial mod and is not affiliated with Rockstar Games.

See [CHANGELOG.md](CHANGELOG.md) for version history.
