# Changelog

## 1.2.0

- Simpler setup, optional dependency installation and verified stable updates from GitHub.
- Faster crate collection and FF-SR suppressor fitting. A gold receipt icon confirms fitting at pickup. The native wheel still uses the stock image.
- Native Dispatch and Eagle One messages, manual parachute checks and fewer repeated inventory reads.
- Lower CPU use with the same behavior: fewer game calls while the app is closed or a rental is active, and fewer temporary allocations during searches and flights.

## 1.2.0-rc4

- Experimental Assassin FF-SR fitting on the held weapon object. Check both the component and the silencing flag. Refit on redraw only for a matching inventory identifier. Named variant still requires separate confirmation.

## 1.2.0-rc3

- Faster weapon collection while the phone is closed. Inventory changes still require confirmation.
- Assassin now requests the Internal Affairs FF-SR and its matching suppressor. Variant and silencing are checked separately. Long Range retains the FF-50.
- The named variant is requested only for a newly supplied rifle to preserve existing customizations.

## 1.2.0-rc2

- Setup checks GitHub once at launch. Press U to review and confirm a newer stable release. The local installer checks the GitHub digest and the payload manifest.
- Removed Advanced Tools from the player menu. Actions follow installation state. Drop a VODKA folder onto INSTALL.cmd to change targets.

## 1.2.0-rc1 — test build

- Setup can install verified VISE 0.9.9 and Phone Kit 0.3.0 packages with player consent. Offline ZIPs are supported.
- Use 1 to install, 2 to repair, 3 to report a crash and 4 to uninstall. A opens advanced tools.
- Dispatch and Eagle One messages use the existing native HUD. Vehicle navigation stays under Vehicles.
- Test the new setup on Windows before publishing. The FF-50 suppressor and parachute still need in-game confirmation.

## 1.1.1 (local test build)

- Assassin FF-50 now tries to release the factory muzzle slot without deleting its part. Check silencing after redraw.
- Extraction checks the live catalogue for a manual parachute on boarding. Verify ownership after the request.
- Reduce repeated inventory reads and flight allocations. Rank installation folders by readiness and check the Phone Kit host.
- Both equipment changes need in-game confirmation.

## 1.1.0 (2026-12-30)

### New

- **Weapons crate:** seven kits, from Assassin to Explosives, delivered 50 to 80 m from you with full ammunition.
- **Clear wanted level:** clears the stars and what the police know about you. You pay only once that is done.
- **Extraction:** a helicopter picks you up and flies you to your GPS point. You pay after the flight.
- **Armored vehicles:** Patriot '92 and Stockade '99, delivered next to you.
- **Unmarked police cars:** Stanier G2, Buffalo '19 and Bison 1800, with hidden lights and a siren, delivered next to you.
- **Update notice:** the app tells you when a new version is on GitHub. Nothing is downloaded.

### Changed

- Fees follow your BuckMe balance, over eight levels. Vehicles cost €1,500 to €45,000.
- New app layout: larger text, vehicles sorted in four groups, one line per service, and pictures of the new vehicles.
- The fuel of the rented vehicle lasts twice as long.
- Each service has its own wait.
- Pay 'n' Spray does not let rented vehicles in: they cannot be stored, sold, repaired or repainted there.

### Fixed

- Getting in or out of a vehicle with the app open could block the phone until the game was restarted.
- The installer refused to uninstall any version other than 1.0.x.

### Not confirmed in game yet

The Pay 'n' Spray block on unmarked police cars, the new weapons, their suppressors and full ammunition, body armor, the latest fees and the update notice passed the tests outside the game only.

<details>
<summary>Test builds, rc1 to rc36</summary>

### 1.1.0-rc36

- Unmarked Stanier: shown about 2 seconds sooner, since the mod no longer tries all four police versions of it.
- The log now names the police markings and the trackers that the game would not take off.
- Suppressors: the mod now asks the game for them in a different way. With rc32 and rc33 the game answered yes and fitted none. Not confirmed in game yet.
- Ammunition: when the game does not give its limit, the mod asks for more than any weapon can take and the game stops at its own maximum.

### 1.1.0-rc35

- Assassin kit: the FF-50, the most powerful sniper rifle in the game, replaces the Laird 350.
- Suppressors: the mod now asks several times, in case you own other copies of the same gun, and makes room for the suppressor on a gun it has just given. The final message names the guns that have one and those that don't. Not confirmed in game yet.

### 1.1.0-rc34

- Weapon kits: the selected kit is always fully visible, with the next one below it. Back comes after the last kit instead of covering the list. Same scrolling on the other long pages.
- Pay 'n' Spray and workshops, unmarked police cars: they are now really pushed back. In rc33 a wrong check could keep this from ever starting. If the push has no effect, the car is put back in the street within a quarter of a second. If the shop still takes it, its menu no longer accepts a choice, only Quit. Not confirmed in game yet.
- Unmarked police cars never get a tracker, not even next to a shop.

### 1.1.0-rc33

- Unmarked police cars: the car stays hidden while the mod fits it, for about 1 to 4 seconds, so its police look no longer shows on arrival. The arrival message comes once it is ready.
- Unmarked police cars, and any ground vehicle that refuses the military tracker, are now pushed back in front of Pay 'n' Spray and workshops, with a message. Before, these cars could still be stored and sold there. Not confirmed in game yet.

### 1.1.0-rc32

- Weapons crate: seven kits instead of three.
  - Assassin (new): Laird 350 sniper rifle, Girardi ES9 pistol, Combat Knife.
  - Stealth: Duke 556 assault rifle, VF5 SMG, Klose K17 pistol. The sniper rifle moved to Assassin.
  - Special Forces: unchanged.
  - Close Quarters (new): body armour, PD-90 SMG, AZ1200 shotgun, Flash Grenades, Survival Knife.
  - Heavy Assault (new): body armour, M350 LMG, KVGA-12 automatic shotgun, Frag Grenades, Molotovs.
  - Long Range (new): body armour, FF-50 sniper rifle, M306 TMR rifle.
  - Explosives: unchanged.
- The mod now tries to fit a suppressor on every gun of the Assassin and Stealth kits. If the game refuses, you keep the gun and a message names it: Ammu-Nation fits one. Not confirmed in game yet.
- Already carrying two handguns? The pistol waits in the crate, and the app lets you swap it.
- New picture of the Buffalo '19.

### 1.1.0-rc31

- Fees at every balance: unmarked police cars, Patriot '92 and Stockade '99 cost 20% more, the Buzzard 15% more.
- From €100,000, the weapons crate, clearing the wanted level and the extraction cost about 50% more, up to €13,500, €75,000 and €20,000. The extraction fee now rises at every balance level. Below €100,000 their fees are unchanged.

### 1.1.0-rc30

- Vehicle fees: a new level from a balance of 100,000, and higher fees from there on. The highest fee is now 45,000 instead of 30,000 (Rhino Tank from 1,000,000). Fees under 100,000 are unchanged.
- Weapons crate, clear wanted level and extraction: same fees as before at every balance.

### 1.1.0-rc29

- Rented vehicles are no longer meant to be stored in a garage or sold. The mod turns off the game's respray switch on them, and fits a military tracker while you drive one next to a Pay 'n' Spray or a workshop. The tracker comes off as you leave. Shops may refuse repairs and paint on them too. Older rentals still in the world are covered until you restart the game.

### 1.1.0-rc28

- Pictures taken in game for the Stanier G2, the Buffalo '19 and the Bison 1800, in place of the drawings.
- The "Unmarked" group is now called "Unmarked police".

### 1.1.0-rc27

- Unmarked cars are now meant to be real unmarked police cars: a siren, its sound and hidden lights, without light bar or markings. The horn (L3) switches them on and off. The mod asks for these parts on the plain car first; if the game refuses, it uses the model's own police version and takes its visible markings off. The app says whether the siren was fitted.
- The Granger 3600LX has no police version with a siren in the game, so the Bravado Bison 1800 replaces it, at the same prices.
- Landstalker XL removed: its windows did not hold in game. The window repair, only used for it and the unmarked cars, goes with it.

### 1.1.0-rc26

- Pictures taken in game for the Patriot '92 and the Stockade '99, in place of the drawings.

### 1.1.0-rc25

- Unmarked cars are now reinforced like the Landstalker XL: the mod asks the game for bulletproof body, glass and tires, and keeps bullets from wearing them down. The app says whether the glass was accepted, and does not call them armored. Broken windows are repaired when the game allows it. Prices are unchanged.

### 1.1.0-rc24

- Armored and unmarked cars are delivered at a free place next to you, 9 to 50 m away, off the road when possible. Tanks, aircraft and the APC keep their pickup points.
- Landstalker XL: its bulletproof windows broke after a few shots in game, so the app now calls it reinforced, not armored. The mod tries the game's strongest body part on it, keeps bullets from wearing it down, and repairs broken windows when the game allows it. The Patriot '92 and the Stockade '99 are unchanged.

### 1.1.0-rc23

- Three armored vehicles: Landstalker XL, Patriot '92 and Stockade '99. The first two get the game's own bulletproof body, glass and tires, and the app says what was confirmed on the delivered vehicle. The Stockade keeps its standard armor, with tires that do not burst. Explosives still destroy them.
- Three unmarked cars: Stanier G2, Buffalo '19 and Granger 3600LX, the civilian versions of models the police drive. No markings, light bar or siren. The game picks the color.
- These six are delivered unlocked and need no cloned key.
- The vehicle list is in four groups: Military, Armored, Unmarked and Air.

### 1.1.0-rc22

- The outfit crate is out for now. The mod no longer touches your clothes. Everything else is unchanged.

### 1.1.0-rc21

- Extraction: the game's own vehicle tracker is taken off the helicopter, when it is created and again once you are aboard, as on the rented vehicles. The flight and the landing are unchanged.

### 1.1.0-rc20

- Extraction: once the helicopter comes down, it lands. A passing car or a player walking up no longer sends it back up. Only something about 1 m under it makes it stop, for 4 seconds at most, without climbing. The same goes for the landing at the GPS point. In the air it touches nobody, and it only becomes solid once nothing stands inside it.
- Extraction: a passing car no longer makes it look for another place. Less new traffic appears while it lands and waits.
- Extraction: when Jason and Lucia are together, it waits for the second one, and gives them a seat if they are too slow. It flies off after the ride only once both are out. Alone, it leaves at once.
- Extraction: switching between Jason and Lucia aboard no longer ends the flight.

### 1.1.0-rc19

- Extraction: the flight is scripted from start to end. The helicopter stays level, climbs over tall buildings, slows down gently and comes straight down. The game's own pilot orders, which made it tumble and land in a house, are no longer used. It is always the same kind of pilot.
- Extraction: it lands on a road or on clear open ground. The place is checked again from above, and refused if a building or a tree is within 10 m. It waits above if a car or you are in the way.
- Outfits stay on after bullets and wounds: the same outfit is put back on if the game or another mod removes it. Your own clothes are still kept.
- Weapons and outfits each have their own crate and their own 5-minute wait. Every service now waits on its own.
- One press opens a crate. No more holding, no more percentage.
- Every weapon, grenade and bomb comes with the most ammunition you can carry. Body armour is tried again if the game does not confirm it.
- App: the selected line of a long list is always fully visible.

### 1.1.0-rc18

- Extraction: the helicopter flies to the GPS point you set on the game map, and lands on the nearest free ground. Without one, the button is grey and says so.
- The app shows the distance before you call. Move the point after the call or in flight and the helicopter follows; remove it and it keeps the last one.
- If nothing is safe within about 400 m, it drops you at a CIA helicopter point for free.
- The GPS point is only read, never set, moved or cleared.
- New outfit crate: Police, Military, Special Forces, Mascot or Hazmat, for Jason and Lucia, €500 to €5,000 depending on your balance. It shares the crate and the wait of the weapons. Your own clothes are kept, and you get them back for free in the app.

### 1.1.0-rc17

- Extraction: you board as a passenger, straight into a seat. The helicopter can no longer be stolen nor its pilot pulled out, so boarding is not a theft, and it leaves as soon as you are aboard.
- Extraction: the approach and the landing are flown level, faster at first and slowly near the ground. The mod also flies to the destination if the pilot does not.
- Extraction: a pilot lost on the ground ends it for free. You only get the controls in mid-air.
- The weapons crate costs €1,500 to €9,000.
- No more animation or hammer on the crate: hold the button for 3 seconds, the prompt shows the progress.
- Body armour you already wear is made new, and it no longer stays in the crate.
- When you open the app, it asks GitHub for the latest official version, at most once an hour. If yours is older, a message appears in the game and on the home page. Nothing is downloaded.

### 1.1.0-rc16

- The weapons crate comes in three kits: Explosives, Stealth and Special Forces, with two long weapons at most, as in the game's weapon wheel.
- No weapon is given out of sight any more. The mod no longer raises the game's limit of long weapons: with a full wheel, the others stay in the crate and the app lets you swap one.
- Holding the button plays an animation for 3 seconds, and the prompt shows the progress.
- Clear wanted level costs €2,500 to €50,000.
- Extraction: roofs and bridges are recognised and refused as landing places. A pilot who stops elsewhere is ordered again, then the helicopter is set down on the checked place.
- The fuel of the rented vehicle lasts twice as long.

### 1.1.0-rc15

- The weapons crate is now the nailed wooden crate found in the containers at the docks, for everyone. The model detection of the earlier test versions is gone.
- It also opens by holding E on the keyboard.
- The app explains the red gun icon: it means that your weapon is visible, and it goes once you put it away.

### 1.1.0-rc14

- Extraction is no longer refused for lack of room. The helicopter looks for the nearest free place up to 140 m away, needs less space than before, and a map pin shows where it lands.
- With no free place at all, it hovers next to you and you board from below.

### 1.1.0-rc13

- Clear wanted level also makes the police forget your face, your outfit and your vehicle, and officers nearby look away for 15 seconds. You pay only once all of it is confirmed.
- It can also be used without stars while the police still recognise you. The app says what they know.
- Its fee follows the two new steps: €12,000 from €500,000 and €25,000 from €1,000,000. Lower fees do not change.

### 1.1.0-rc12

- The weapons come in a wooden crate. Hold Y (Triangle) next to it to break in; a short press does nothing.
- Test version: standing next to one of the game's own wooden crates makes that model the one of the next deliveries.
- If the game refuses the wooden crate, the military crate of the earlier versions is delivered instead.

### 1.1.0-rc11

- The weapons crate follows the two new fee steps: €5,000 from €500,000 and €10,000 from €1,000,000. Its lower fees do not change.

### 1.1.0-rc10

- Two more fee steps for vehicles, at €500,000 and €1,000,000. The highest fee is now €30,000 (Rhino Tank from €1,000,000). Fees below €500,000 do not change.
- The weapons crate, Clear wanted level and the extraction keep their highest fees: €2,000, €4,000 and €9,000.

### 1.1.0-rc9

- Clear wanted level can be used again after 10 minutes (it was 15).
- A service button that cannot be used is now clearly grey and says why, for example "No stars to clear" or "Available in 09:59".
- The buttons of a service page stay in view, even with a message at the top. Darker backgrounds and lighter text are easier to read in game.

### 1.1.0-rc8

- Fix: the extraction no longer refuses with "Go outside first" in the open. The game's interior number is not reliable outdoors: only the landing place is checked now, and it must have open sky above it.
- Free places near a vehicle pickup point are no longer skipped for the same reason.

### 1.1.0-rc7

- The weapons crate can be ordered while driving. Above about 30 km/h the order waits and the crate is delivered once the player slows down, instead of failing. It can be cancelled for free while it waits, and lapses for free after 10 minutes.
- Fix: getting out of a vehicle with the app open could block the phone until the game was restarted. Phone Kit 0.3.0 waits for good for the screen of a phone that left the hand. The vehicle button now closes the app first, and the next press gets in or out. Boarding the helicopter and taking the weapons from the app close it first too.
- Fix: "Go outside first" was shown in some open places to which the game gives an interior number. Only a place under a roof is refused now, and the crate can be ordered from indoors: it lands outside.
- When there is no free place beside the road, the crate can be put down on it.
- Clear wanted level now costs €1,000 to €4,000 by balance (it was €4,000 to €10,000).

### 1.1.0-rc6

- New app layout: the home screen shows the current rental, the vehicles, then one line per service. Vehicles have their own page, sorted by ground and air.
- Larger, clearer text that follows the size of the phone screen. The service pages list their conditions one per line.
- No change to orders, fees or deliveries.

### 1.1.0-rc5

- New: the weapons crate replaces the Weapons Car. Order it anywhere outdoors: it is delivered 50 to 80 m from the player and marked on the map.
- Inside: Duke 556, FF-SR sniper, Super400 shotgun, VF5, H-AT RPG, GLR40, and 5 each of frag grenades, sticky bombs, molotovs and flash grenades.
- The fee is €500 to €2,000 by balance, taken once the crate is there. It can be ordered again after 5 minutes.
- The number of long guns the player can carry is raised until the game restarts, and each long gun gets a second try. What does not fit stays in the crate, and the player's own weapons are never replaced.

### 1.1.0-rc4

- New: Extraction, on the home screen of the app. A helicopter and its pilot land near you, then fly you to the nearest CIA helicopter point at least 1 km away.
- The fee (€2,500 to €9,000 by balance) is taken once, after the flight. Cancelled, interrupted or failed extractions are free.
- It can be used again after 10 minutes. Not available during a mission, indoors or in a vehicle.
- The flight uses the game's own pilot orders, which have not been tried in the real game yet. If the pilot does not react, the helicopter is placed on the landing spot or you get the controls, for free.

### 1.1.0-rc3

- New: Clear wanted level, on the home screen of the app. The stars go first, and the fee (€4,000 to €10,000 by balance) is taken only once the game reads zero stars. If the game refuses, nothing is charged.
- It can be used again after 15 minutes. The wait is kept when the game is closed.
- Not available during a mission.

### 1.1.0-rc2

- New: the Weapons Car, an unmarked Vapid Stanier G2 with weapons in the trunk (Duke 556, VF5, Klose K17, FF-SR sniper, 5 frag grenades). Stand behind the car and use the game prompt to open the trunk, then to take the weapons. The same action is in My rental.
- The player's own weapons are never replaced: what cannot be carried stays in the trunk. A weapon already owned gets ammunition instead.
- Needs the `VISE::_GIVE_ITEM_TO_PED` native (present in VISE 0.9.9 and 1.2.0). Without it, the car cannot be rented and nothing is charged.

### 1.1.0-rc1

- Fees follow the player's BuckMe balance: they step up at €20,000, €50,000, €150,000 and €300,000, and always stay between €1,500 and €10,000.
- If the balance reached another step since the fee was shown, nothing is charged: the app shows the new fee and asks to confirm again.
- The balance in the app is read again at each update, also during a rental.
- Fix: the installer refused to uninstall any version other than 1.0.x.

</details>

## 1.0.0 (2026-12-29)

First official release. Same mod code as rc28; only the version labels and the crash report filter changed.

Known issue: earlier builds sometimes crashed when a destination was set on the map pin. The pin has changed since and the crash was not seen again in the author's test, but the cause is not proven.

## 1.0.0-rc28

- Planes are delivered at points 01, 06, 14 and 16.

## 1.0.0-rc27

- Planes are delivered at airfields only: points 01, 06 and 16. Points 11 (waste water plant) and 14 (dragway) keep ground vehicles or helicopters as before.

## 1.0.0-rc26

- A delivery zone can be drawn from corners walked in game. The vehicle is then placed anywhere it fits entirely inside, with all the checks of rc25. Points without a drawn zone keep the automatic search.
- First places surveyed in game: a drawn zone at point 02 (ground vehicles) and single places at points 01, 02, 03, 11 and 14.
- Helicopters can use every single place, so points 02 and 03 now deliver the Buzzard too. Planes stay at the air points, or in a drawn zone large enough for them.

## 1.0.0-rc25

- Delivery zones instead of fixed points. When the surveyed place is taken, the mod looks for a free place around it (up to 20 m for ground vehicles, 28 m for helicopters and the Dodo, 40 m for jets) as soon as the area is loaded, and the map pin moves there.
- Each place is checked for level, slope, interior and vehicles like the surveyed one, and also for walls, trees, posts and furniture with the line probes that the VISE menu uses. A thin object between two probe lines (0.5 m apart, 1 m for aircraft) can be missed.
- Places surveyed in game around a point are used before that search (none included yet).
- The pickup has its own CIA icon in the list of the big map.
- Standing on the pickup point no longer blocks the delivery when a free place exists nearby.
- The move to another point stays as a last resort, after two attempts, when the whole zone is full. If the probes are not available, the mod works as in rc24.

## 1.0.0-rc24

- The opening screen shows as soon as the app opens. A still picture of it covers the time Phone Kit needs to load the page, and that time counts in the 1.5 seconds.

## 1.0.0-rc23

- Five seconds after an order, a message at the top left says that the vehicle is ready for pickup, where, and how far. Other delivery messages use the same place and never overlap.
- The crash report has one line per delivery: distance, time in the delivery zone and the reason of each refusal.

## 1.0.0-rc22

- Fixed a delivery that waited forever when its pickup point stayed occupied: after two attempts it moves to the next free point, with no extra charge and a message on screen. If no other point is free it keeps trying. No vehicle is removed.
- The area check now looks at what it counted. Entries whose vehicle is gone or on another level no longer block a delivery.
- Faster delivery: the vehicle loads while the place is being checked, and checks run twice as often.
- The same two attempts apply to a refused creation or a slow load, only when nothing was created.
- The reason for a wait is shown on screen, not only in the app.
- CIA seal on the pickup pin (map and minimap). No flashing and no map list entry: the phone stopped opening in the test build that had them.
- Opening screen, shown for 1.5 seconds while the rental status loads.

## 1.0.0-rc19 (2026-12-28)

Not tested in game yet.

### Changed

- The map pin now uses the game's mission objective style. It used the player's own waypoint style, and the game sometimes crashed when a destination was set on the pin. The cause is not proven.

### Fixed

- The installer now looks for a new crash each time its menu is shown, not only when it starts.
- A report made from the menu now lists a recent game crash recorded by Windows. It used to say that none was detected.
- Crash reports leave out launcher logs from older sessions.

## 1.0.0-rc18 (2026-12-28)

- The installer opens the crash report page of this repository.

## 1.0.0-rc17 (2026-12-28)

### Fixed

- The installer announced a crash when there was none. It took any trace from the last 48 hours for a new crash.

### Changed

- The crash message is now a pop-up, shown only when Windows records a new game crash or the game closes with a crash code. It no longer appears in the menu.

## 1.0.0-rc16 (2026-12-28)

Based on the RC15 that works in game on VISE 0.9.9. RC16 itself has not been tested in game yet.

### Added

- New installer: clearer screens, arrow keys, English and French. It lists missing files, offers to open the VISE or Phone Kit page, and continues once they are installed.
- The installer reads the VODKA launcher's own settings to find the game folder.
- Crash detection: start with `INSTALL.cmd` > 5, and a crash creates a report by itself. Nothing is sent.
- The crash report includes the faulting module and offset recorded by Windows, and the newest crash log.
- Delivery waits three seconds after a teleport or fast travel so the new area can load.

### Fixed

- A map pin could stay on the map. The game refuses to remove a pin when VISE runs under another game script, so the mod now tries for longer.
- When the game's vehicle queue is busy, delivery asks again up to eight times. There is no new charge.
- A rental that has despawned is no longer passed to the game's seat check.
- No native call is made if VISE is shutting down.
- Uninstall works again. The installer refused every version after RC11.

### Changed

- Game function lookups are remembered, instead of being repeated about twice a second during a rental.

## 1.0.0-rc15

- Renting another vehicle no longer removes the previous one. Only the latest rental is tracked.
- End rental stops tracking and leaves the vehicle in the world.
- Each new rental uses a different pickup point.

## 1.0.0-rc14

- In-app GPS disabled after a crash reported in RC13. Locate shows distance and direction only.
- Hide and show the map pin from the app.

## 1.0.0-rc13

- Free pickup change when the point is occupied.
