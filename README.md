<p align="center">
  <img src="scripts/phone_kit/apps/blackline/coast.png" width="900" alt="A Blackline chauffeur and a black saloon on the waterfront at sunset">
</p>

<h1 align="center">Blackline Private</h1>
<p align="center"><strong>Private chauffeur jobs for GTA VI Recompiled / VODKA story mode</strong></p>
<p align="center">
  <a href="https://github.com/Ghosty224/Blackline-Private/releases/latest"><img alt="Download Blackline 1.3.0" src="https://img.shields.io/badge/Download-v1.3.0-BE9D63?style=flat-square"></a>
  <a href="https://github.com/dazacode/phone-kit/releases/latest"><img alt="Phone Kit 0.3.0+" src="https://img.shields.io/badge/Phone_Kit-0.3.0%2B-32353D?style=flat-square"></a>
  <a href="https://github.com/letilav0/VISE/releases/latest"><img alt="VISE 0.6.0+" src="https://img.shields.io/badge/VISE-0.6.0%2B-32353D?style=flat-square"></a>
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/Code-MIT-32353D?style=flat-square"></a>
</p>

Start a shift from the in-game phone, pick up passengers across Leonida and earn up to **$4,000 per trip**. Smooth driving helps your passenger rating and tips. Open a receipt after drop-off to see what you earned.

**[Download the latest release](https://github.com/Ghosty224/Blackline-Private/releases/latest)** · [Installation](#installation) · [First shift](#first-shift) · [Fares](#fares) · [Changelog](CHANGELOG.md)

## What's new in v1.3.0

Home and Earnings share a new gold waterfront illustration. Blackline starts at **40% brightness** unless you already saved a preference. To change it, open **Earnings → App brightness** and press **A** or **Enter**.

Coming from v1.2? Install **Phone Kit** before updating. The new app adds three tabs, passenger receipts and a confirmation before ending a shift. Your existing driver statistics use the same story-save format.

<p align="center">
  <img src="docs/home.png" width="31%" alt="Home with shift controls and recent trips">
  <img src="docs/trips.png" width="31%" alt="The five most recent journeys, fares and ratings">
  <img src="docs/earnings.png" width="31%" alt="Earnings with the saved brightness control">
</p>
<p align="center"><sub>Phone preview with sample trips at 40% brightness for readability.</sub></p>

## Requirements

| Component | What you need |
| --- | --- |
| Game | A compatible VODKA runner and the Xbox Series 1.0.2.1 game build targeted by this package |
| Windows | Windows 10 or 11 with Microsoft Edge WebView2 Runtime |
| [VISE](https://github.com/letilav0/VISE/releases/latest) | 0.6.0 or a compatible newer build with the Luau host, game UI bridge and shared script libraries |
| [Phone Kit](https://github.com/dazacode/phone-kit/releases/latest) | 0.3.0 or a compatible newer build. Install the framework package `dazacode.phone-kit`. The sample apps are optional. |

## Installation

Close the game. Download **Blackline-Private-v1.3.0-PhoneKit.zip** from [Releases](https://github.com/Ghosty224/Blackline-Private/releases/latest). The player ZIP contains the mod folder ready for installation. Install VISE and Phone Kit separately.

**Updating an existing copy?** Back up your save and any edited [fare settings](scripts/lib/blackline_config.luau) first. Keep a single copy of Blackline active. If switching installation methods, move the old Blackline files outside the folders scanned by the game. Leave shared VISE and Phone Kit files in place. Restore your preferred fare settings after updating.

### With Keystone

1. Set up [Keystone](https://github.com/dazacode/keystone) and VISE. Extract Phone Kit and Blackline into the game's `mods` folder.
2. Check that `mods/dazacode.phone-kit/mod.json` and `mods/ghosty224.blackline-private/mod.json` sit one folder below `mods`. Remove any extra ZIP wrapper folder.
3. Run `keystone check`, resolve any missing dependencies and start with `keystone play`.

### Manual installation

1. Check that a Phone Kit app opens on your current setup, then exit the game.
2. Inside the player ZIP, open `ghosty224.blackline-private`. Merge its `scripts` folder into the game folder containing your existing `scripts`. Replace matching Blackline files only.
3. Check that `scripts/paradise_taxi_driver.luau` and `scripts/phone_kit/apps/blackline/app.json` exist. Restart the game.

## First shift

1. Load a story save and get behind the wheel of a civilian car with a free passenger seat.
2. Open **Blackline Private → Start shift**. When the app shows **Ready**, close the phone completely to start receiving requests.
3. Respond to the booking prompt. Offers are accepted automatically when the countdown expires. Follow the GPS to the pickup, wait for boarding and drive to the destination.
4. Open **Trips** to review your last five receipts. **Earnings** shows totals for the current save, average fare, rating, best streak and most frequent drop-off area.
5. Choose **End shift** and confirm. Ending mid-trip cancels that fare. Save your game normally to keep your statistics.

| Controller | Keyboard | Action |
| --- | --- | --- |
| D-pad left / right | Left / right | Switch between Home, Trips and Earnings |
| D-pad up / down | Up / down | Move through available actions in order |
| A | Enter | Select or cycle brightness |
| B | Backspace / Esc | Go back or close the app |

Navigation stops at the edges. Returning from a receipt restores the selected trip. If you change input devices, close Blackline and reopen it.

## Fares

| Setting | Default |
| --- | --- |
| Random base fare | $200–$1,000 |
| Planned distance | $185 per mile |
| Estimated time | $0.30 per minute |
| Maximum including tip | **$4,000** |

Requested distances range from 0.5 to 12 miles. Each shuffled set of 20 requests includes two executive routes of 7–12 miles. Available roads and pickup locations can change the actual distance. Detours and delays do not increase the fare. Payments go to BuckMe, with cash as a fallback when the account is unavailable.

Edit [blackline_config.luau](scripts/lib/blackline_config.luau) with the game closed to adjust prices and distance bands. Brightness is a separate app setting. From 40%, the next selections are 100%, 80%, 65%, 50% and back to 40%.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Missing icon | Check the next phone page, folder paths, Phone Kit and WebView2. Look for a duplicate driver. |
| Stuck on Connecting or UI01 | Replace the complete Blackline app folder and restart the game. Check for mixed versions. |
| PK01 | Verify that another Phone Kit app opens. |
| BL01 or BL02 | Load a story save. Look for `Blackline Private 1.3.0 \| Phone Kit bridge ready` in `vise.log` and check for conflicting scripts. |
| UI02 | Check `phone_kit_host.log` for a rendering error. |
| D-pad unresponsive | Try the arrow keys. Look for `Direction input` in `phone_kit_host.log` and `backup D-pad active` in `vise.log`. |

For a [bug report](https://github.com/Ghosty224/Blackline-Private/issues), include the error code, runner and dependency versions, controller type and relevant log lines. Remove personal paths first. See [validation notes](VALIDATION.txt) for test coverage.

To uninstall, close the game and remove the Blackline mod folder or only the Blackline files from a manual install. Keep shared dependencies used by other apps.

## Credits

Blackline Private by Ghosty224 is an unofficial fan project. Based on [OberDriver](https://github.com/armaku-mods/OberDriver) by Armaku under the [MIT licence](LICENSE). Earlier phone drawing work credited to Sylvester404's VICEHUSTLING. Thanks to dazacode for [Phone Kit](https://github.com/dazacode/phone-kit) and the [VISE](https://github.com/letilav0/VISE) project. Inter by The Inter Project Authors is distributed under the [SIL Open Font License](scripts/phone_kit/apps/blackline/OFL.txt). The waterfront illustration was generated for Blackline Private.
