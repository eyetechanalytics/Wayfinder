# Wayfinder Menu

Wayfinder Menu is a free keyboard launcher and text expander for Windows, built with AutoHotkey v2. Press one hotkey to open a menu of your own folders, files, websites, email links, notes and keystrokes. It also gives you custom global hotkeys, text-expansion auto strings, and menus that change with the app or website you are using.

**Version:** 2.3.0
**Platform:** Windows 10 and 11 recommended (Windows 7 or later)
**Website:** https://eyetechanalytics.com/wayfinder/

## Hotkeys

All of these can be changed in Settings.

- **Windows + Space:** show the main menu
- **Ctrl + Alt + M:** show the menu for the current app or website
- **Ctrl + Alt + N:** create a context category for the current app or website
- **Ctrl + Alt + A:** add an item to the current context
- **Ctrl + Alt + R:** show the quick reference
- **Middle mouse button:** optional way to open the main menu

## What is in 2.3.0

- Fixes the 2.2.0 program file, which stopped with an error at startup.
- Update window that lists what changed and offers Update Now, Remind Me Later, or Skip This Version.
- Hotkeys keep working after you add, change or delete one.
- Tray icon menu, About window, safer saving with .bak copies, and accessibility fixes for high contrast themes and screen readers.

See [RELEASE_NOTES.txt](RELEASE_NOTES.txt) for the full list.

## User manual

Read it online at https://eyetechanalytics.com/wayfinder/manual/ or in [Docs/wayfinder_menu_user_manual.md](Docs/wayfinder_menu_user_manual.md).

## Install

- **Program:** download `wayfinder_menu.exe` and run it. The executable is code-signed by EyeTech Analytics LLC. On first run, choose to install it to `Documents\Wayfinder Menu` or to run it in portable mode.
- **Script:** install [AutoHotkey v2](https://www.autohotkey.com/), download `wayfinder_menu.zip`, extract it and run `wayfinder_menu.ahk`.

Your items are stored as plain text files (`menu_items.txt`, `categories.txt`, `hotkeys.txt`, `autostrings.txt`, `settings.txt`) in the Wayfinder Menu data folder.

## Updates

Wayfinder Menu reads `Wayfinder_version.txt` and `RELEASE_NOTES.txt` from this repository's `main` branch and downloads `wayfinder_menu.exe` from the same place. A downloaded update is installed only if Windows reports a valid signature from EyeTech Analytics LLC and the file carries the announced version number.

To publish a release: set the version in `wayfinder_menu.ahk` (the `SetVersion` line and `CURRENT_VERSION`), build and sign `wayfinder_menu.exe`, then commit it together with the source, `RELEASE_NOTES.txt` and `Wayfinder_version.txt` in one push to `main`. `Wayfinder_version.txt` is what makes installed copies offer the update, so never push it ahead of the signed program.

## Build

Compile `wayfinder_menu.ahk` with Ahk2Exe using the AutoHotkey v2 64-bit base file, with `wayfinder_icon.ico` in the same folder. Keep every line of the script shorter than 65,535 characters: Ahk2Exe cuts longer lines, which is what broke the 2.2.0 program file.

## License

MIT License. See [LICENSE](LICENSE).

## Contact

wayfinder@eyetechanalytics.com, (859) 357-2940
