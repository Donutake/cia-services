# CIA Services

**Rent tanks, jets and helicopters from your in-game phone in GTA VI.** An unofficial single-player mod for VODKA on Windows.

[Français](README.fr.md) · [Report a crash](../../issues/new?template=crash.yml) · [Changelog](CHANGELOG.md)

> [!WARNING]
> **Do not teleport with a mod menu during a rental.** It breaks deliveries, because the pickup area is not loaded yet when you arrive. Drive, fly or swim to the pickup. If you teleported anyway, wait a few seconds 150 to 180 m from the pickup, or use **Change pickup (free)** in the app.

## What it does

- Seven vehicles, paid once from your BuckMe balance.
- 16 outdoor pickup points, with a CIA pin on the map, the minimap and the list of the big map.
- If the place is taken, the mod looks for a free one nearby. After two failed attempts, it moves the pickup to another point for free.
- Planes are delivered at four points only: 01, 06, 14 and 16.
- A message on screen tells you when the vehicle is ready and how far it is.
- Rent again after 5 minutes: earlier vehicles stay in the world.

| Vehicle | Price |
| --- | --- |
| Rhino Tank | €5,000 |
| P-996 LAZER | €4,000 |
| Buzzard | €3,000 |
| APC, Shamal, Nimbus, Dodo | €2,000 each |

## Install

You need Windows 10 or 11 (64-bit), VODKA, [VISE](https://github.com/letilav0/VISE/releases) and [Phone Kit](https://github.com/dazacode/phone-kit/releases).

1. Close the game, VODKA and Phone Kit.
2. Download the ZIP from [Releases](../../releases) and extract all of it.
3. Run `INSTALL.cmd`, pick your VODKA folder and choose **1**.
4. Start the game and open **CIA Services** on the phone.

The installer checks VODKA, VISE and Phone Kit first. If one is missing, it lists the missing files, offers to open the right GitHub page, and continues by itself once they are installed. Your previous version is backed up.

![The installer](docs/installer.png)

## How to rent

1. Choose a vehicle and confirm the price.
2. Follow the map pin. The app never changes your GPS, so set your destination on the game map.
3. The vehicle is delivered when you are about 150 to 180 m away and the area is clear.
4. The next rental is available after 5 minutes.

**End rental** stops tracking the vehicle, without a refund. Closing the game also ends the rental.

## If the game crashes

We are sorry. Send us the crash report and we will fix the issue within 24 hours.

1. Before you restart the game, run `INSTALL.cmd` and choose **2**.
2. Read the file and remove anything private.
3. [Open a crash report](../../issues/new?template=crash.yml) and drop the file into it.

Reports are saved in `%LOCALAPPDATA%\CIA Services\Crash Reports`. Nothing is ever sent automatically. To have crashes detected for you, start with `INSTALL.cmd` > **5** and leave the window open while you play.

## Compatibility

| | Tested in game | Tested outside the game |
| --- | --- | --- |
| VISE 0.9.9 | Works in the author's test (RC28, same mod code as 1.0.0). An earlier build sometimes crashed when a destination was set on the map pin; the pin has changed since, but the cause is not proven | Pass |
| VISE 1.2.0 | Not yet tested | Pass |

Tests outside the game run the mod in VISE's own Luau engine with a simulated game. They do not prove that it is stable in game.

## Uninstall

Run `INSTALL.cmd` and choose **3**. A backup stays in `VODKA\.cia-services`. Your saves and other mods are not touched.

## For developers

`source/CIA Services/` is exactly what players receive.

```sh
git clone --depth 1 --branch v1.2.0 https://github.com/letilav0/VISE ../VISE
python3 tools/build_release.py               # manifest and dist/ ZIP
VISE_DIR=../VISE python3 tools/verify.py     # needs Python 3, Node.js and Lua 5.4
```

`tools/test_vise.py` explains how to run the tests in VISE's engine.

## Licence and credits

The code is under the [MIT licence](LICENSE). Images, names and logos are not: see [NOTICE](NOTICE.md).

Thanks to [VISE](https://github.com/letilav0/VISE) by letilav0 and [Phone Kit](https://github.com/dazacode/phone-kit) by dazacode. Both are separate projects and are not included here.

This is a free fan project. It is not affiliated with or endorsed by Rockstar Games, Take-Two Interactive or the Central Intelligence Agency.
