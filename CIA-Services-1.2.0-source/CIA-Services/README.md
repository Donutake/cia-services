# CIA Services

**Your in-game phone now has a CIA contact.** Rent tanks, jets, armored and unmarked police cars, order weapons, lose the police or call a helicopter to get you out. An unofficial single-player mod for GTA VI on VODKA (Windows).

[Français](README.fr.md) · [Download](../../releases/latest) · [Report a crash](../../issues/new?template=crash.yml) · [Changelog](CHANGELOG.md)

> [!WARNING]
> **Do not teleport with a mod menu during a rental.** It breaks deliveries, because the pickup area is not loaded yet when you arrive. Drive, fly or swim to the pickup. If you teleported anyway, wait a few seconds 150 to 180 m from the pickup, or use **Change pickup (free)** in the app.

## Version 1.2.0

Setup can install missing dependencies and check stable GitHub releases. Crate pickup is faster. A gold suppressor on the Assassin receipt confirms fitting at pickup. The stock wheel image can remain unchanged. The Internal Affairs variant is not guaranteed. Extraction checks for a parachute on boarding. Verify it before jumping and deploy manually.

## What it does

- **12 vehicles:** military, armored, unmarked police and aircraft.
- **Weapons crate:** seven kits, delivered near you.
- **Clear wanted level:** the police forget your face, outfit and vehicle.
- **Extraction:** a helicopter picks you up and flies you to your GPS point.
- **Fees that follow your BuckMe balance:** cheap when you are broke, expensive when you are rich.
- **Update notice:** the app tells you when a new version is out.

![The app's three new services: weapons crate, clear wanted level and extraction](docs/services.jpg)

## Fees

The fee depends on your BuckMe balance when you order. It is shown before you confirm and taken once.

![Bar chart of the Rhino Tank fee, from €3,000 under a €20,000 balance to €45,000 from €1,000,000, with three other fees below](docs/prices.jpg)

| Vehicle or service | Under €20,000 | From €20,000 | From €50,000 | From €100,000 | From €150,000 | From €300,000 | From €500,000 | From €1,000,000 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Rhino Tank | €3,000 | €4,000 | €6,000 | €12,000 | €18,000 | €24,000 | €33,000 | €45,000 |
| P-996 LAZER | €2,500 | €3,500 | €5,000 | €10,500 | €16,000 | €21,000 | €30,000 | €43,000 |
| Buzzard | €2,300 | €2,900 | €4,600 | €9,800 | €13,800 | €19,000 | €27,600 | €41,400 |
| APC, Shamal, Nimbus, Dodo | €1,500 | €2,000 | €3,000 | €6,000 | €9,000 | €12,000 | €18,000 | €27,000 |
| Patriot '92 (armored) | €2,400 | €3,000 | €4,200 | €8,400 | €12,600 | €17,400 | €25,200 | €37,800 |
| Stockade '99 (armored) | €1,800 | €2,400 | €3,600 | €7,200 | €10,800 | €14,400 | €21,600 | €32,400 |
| Stanier G2, Buffalo '19, Bison 1800 (unmarked police) | €1,800 | €2,100 | €2,700 | €5,400 | €8,400 | €10,800 | €15,600 | €21,600 |
| Weapons crate | €1,500 | €2,000 | €2,500 | €4,000 | €5,500 | €7,000 | €10,000 | €13,500 |
| Clear wanted level | €2,500 | €5,000 | €7,500 | €12,000 | €15,000 | €22,500 | €45,000 | €75,000 |
| Extraction | €2,500 | €3,500 | €5,000 | €8,000 | €10,500 | €13,500 | €16,500 | €20,000 |

## Install

When a newer stable GitHub release is available, press U to review it.
Drag the VODKA folder onto INSTALL.cmd to change the game folder.

You need Windows 10 or 11 (64-bit), VODKA, [VISE](https://github.com/letilav0/VISE/releases) and [Phone Kit](https://github.com/dazacode/phone-kit/releases).

1. Close the game, VODKA and Phone Kit.
2. Download the ZIP from [Releases](../../releases) and extract all of it.
3. Run `INSTALL.cmd`, pick your VODKA folder and choose **1**.
4. Start the game and open **CIA Services** on the phone.

Setup offers to install missing dependencies from GitHub with your approval. The tested package versions are VISE 0.9.9 (without its optional trainer) and Phone Kit 0.3.0. For offline installation, put `VISE-Runner-Bundle-0.9.9-windows-x64.zip` and `dazacode.phone-kit-0.3.0.zip` next to `INSTALL.cmd`. Setup checks SHA-256 hashes before installation. Conflicting installations require manual repair. Press **2** to restore CIA Services from this ZIP. Shared dependencies stay installed if a later step fails or you remove CIA Services.



## Vehicles

![The 12 vehicles to rent: military, armored, unmarked police and aircraft](docs/vehicles.jpg)

1. Choose a vehicle and confirm the price.
2. **Tanks, aircraft and the APC** come to one of 16 outdoor pickup points, marked by a CIA pin on the map, the minimap and the list of the big map. The vehicle is delivered when you are about 150 to 180 m away and the area is clear.
3. **Armored and unmarked cars** come to you, at a free place 9 to 50 m away. Order them outdoors and stay on foot, or stop your car.
4. The next rental is available after 5 minutes. Earlier vehicles stay in the world.

Good to know:

- If the pickup is taken, the mod looks for a free place nearby. After two failed attempts, it moves to another point for free.
- Planes are delivered at points 01, 06, 14 and 16 only.
- The fuel of the vehicle you are renting lasts twice as long.
- **End rental** stops tracking the vehicle, without a refund. Closing the game also ends the rental.
- **Pay 'n' Spray does not let rented vehicles in.** You cannot store, sell, repair or repaint them there. Unmarked police cars are pushed back in front of the door. Older rentals are only covered until you restart the game.

**Armored:** the Patriot '92 gets the game's bulletproof body, glass and tires. The Stockade '99 keeps its standard armor, with tires that do not burst. Explosives still destroy both.

**Unmarked police:** the Stanier G2, Buffalo '19 and Bison 1800 have no markings and no light bar, but hidden lights and a siren. The horn (L3) switches them on and off. Body and tires are reinforced, but the windows can break. Officers who see you up close can still come after you. The game picks the color.

## Weapons crate

![The seven weapon kits of the crate and what each one contains](docs/weapon-kits.jpg)

Order it anywhere outdoors, on foot or driving. It is delivered 50 to 80 m from you, with a map pin. If you drive fast, it comes once you slow down. Stand next to the wooden crate and press **E**, or **Y** (Triangle).

| Kit | Contents |
| --- | --- |
| Assassin | FF-SR sniper rifle, Girardi ES9 pistol, combat knife |
| Stealth | Duke 556 assault rifle, VF5 SMG, Klose K17 pistol |
| Special Forces | Body armor, Duke 556, Super400 shotgun, frag grenades, sticky bombs, combat knife |
| Close Quarters | Body armor, PD-90 SMG, AZ1200 shotgun, flash grenades, survival knife |
| Heavy Assault | Body armor, M350 LMG, KVGA-12 automatic shotgun, frag grenades, molotovs |
| Long Range | Body armor, FF-50 sniper rifle, M306 TMR rifle |
| Explosives | GLR40 grenade launcher, H-AT RPG, frag grenades, sticky bombs, molotovs |

- **Suppressors:** the mod tries to fit one on every gun of the Assassin and Stealth kits. If the game refuses, you keep the gun and a message names it: Ammu-Nation can fit one.
- Everything comes with the most ammunition you can carry.
- The weapon wheel holds two long weapons and two handguns. If yours is full, the others stay in the crate, and the app lets you swap one. Nothing is swapped unless you ask.
- Available every 5 minutes.

## Clear wanted level

- Clears the stars and what the police know about you: face, outfit and vehicle. You pay only once that is done.
- Officers nearby look away for 15 seconds, so you can leave. A new crime starts a new search.
- Works on foot or in a vehicle, not during a mission. Available every 10 minutes.
- The red gun icon means that your weapon is visible: put it away.

## Extraction

1. Set a GPS point on the game map, at least 200 m away.
2. Call the helicopter on foot, outdoors. It lands on a road or clear ground up to 140 m from you, with a map pin. If there is no room, it hovers next to you: get under it and choose **Board**.
3. It flies you to your GPS point and lands close to it. You pay after the flight.

- Move the point during the flight and the helicopter follows.
- If Jason and Lucia are together, it waits for both.
- You ride as a passenger: the helicopter cannot be stolen.
- If nothing is safe around your point, it drops you at a CIA helicopter point for free. If the pilot is lost, you pay nothing.
- Available every 10 minutes. The app reads your GPS point and never changes it.

## Updates

When you open the app, it asks GitHub for the number of the latest version, at most once an hour. If yours is older, a message tells you in the game. Nothing is downloaded, and nothing about you or your game is sent.

## If the phone no longer opens

Phone Kit 0.3.0 can block the phone when it leaves your hand while an app is open, for example after an accident. Loading a save does not help: quit the game and start it again. CIA Services closes its app before you get in or out of a vehicle to avoid this.

## If the game crashes

We are sorry. Send us the crash report and we will fix the issue within 24 hours.

1. Before you restart the game, run `INSTALL.cmd` and choose **3**.
2. Read the file and remove anything private.
3. [Open a crash report](../../issues/new?template=crash.yml) and drop the file into it.

Reports are saved in `%LOCALAPPDATA%\CIA Services\Crash Reports`. Nothing is ever sent automatically.

## Compatibility

| | Tested in game | Tested outside the game |
| --- | --- | --- |
| VISE 0.9.9 | FF-SR suppressor confirmed by the author in RC4. Full 1.2.0 and manual parachute validation pending. | Static checks passed |
| VISE 1.2.0 | Not yet tested | Pass |

**Known issue:** an early build sometimes crashed when a destination was set on the map pin. The pin has changed since and the crash was not seen again in the author's test of 1.0.0, but the cause is not proven.

Offline checks cover simulated gameplay, phone UI, package integrity and static script validation. They do not replace in-game testing.

## Uninstall

Run `INSTALL.cmd` and choose **4**. A backup stays in `VODKA\.cia-services`. Your saves and other mods are not touched.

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
