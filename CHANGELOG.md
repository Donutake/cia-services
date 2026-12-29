# Changelog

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
