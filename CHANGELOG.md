# Changelog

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
