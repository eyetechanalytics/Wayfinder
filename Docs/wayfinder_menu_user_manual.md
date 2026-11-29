# Wayfinder Menu User Manual

This manual covers Wayfinder Menu version 2.3.0 for Windows.

## What Wayfinder Menu does

Wayfinder Menu is a keyboard launcher and text expander. Press one hotkey and a menu of your own items opens: folders, files, websites, email messages, notes and keystrokes. You can also give any program its own hotkey, and set up short triggers that expand into longer text as you type.

Wayfinder Menu also knows which app or website you are in. You can keep a separate set of items for each one and open just that set with a second hotkey.

Everything runs from the keyboard, and everything you add is saved in plain text files that you can back up or move to another computer.

## Keyboard commands

These are the defaults. All of them can be changed in Settings.

| Command | Default keys |
|---|---|
| Open the main menu | Windows + Space |
| Open the menu for the current app or website | Ctrl + Alt + M |
| Create a category for the current app or website | Ctrl + Alt + N |
| Add an item to the current app or website | Ctrl + Alt + A |
| Open the Quick Reference | Ctrl + Alt + R |
| Open the main menu with the mouse | Middle mouse button (optional) |

## Install and first run

### The program

1. Download **wayfinder_menu.exe** from the [Wayfinder page](https://eyetechanalytics.com/wayfinder/). It is code-signed by EyeTech Analytics LLC and needs nothing else installed.
2. Open the file. The First Time Setup window appears.
3. Choose how to run it:
    - **Install to Documents folder (Recommended).** Wayfinder Menu copies itself to `Documents\Wayfinder Menu` and runs from there.
    - **Run in portable mode.** Wayfinder Menu creates a folder named `Wayfinder Menu` next to the file you opened, copies itself into it and runs from there. Nothing is written anywhere else, which suits a USB drive.
4. Choose your preferences: run at Windows startup, create a desktop shortcut, and whether the middle mouse button also opens the menu. The startup and desktop shortcuts apply to the installed mode only.
5. Choose **Continue**. Wayfinder Menu starts and its icon appears in the notification area.

If you close the setup window without choosing, Wayfinder Menu exits and asks again next time.

### The script version

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Download **wayfinder_menu.zip** and extract it.
3. Open **wayfinder_menu.ahk**. Setup starts the same way.

### Where your data is kept

- **Installed:** `Documents\Wayfinder Menu`
- **Portable:** the `Wayfinder Menu` folder beside the program

To see the exact folder, open the main menu and choose **Edit Menu**, then **Settings**. The Installation section shows it.

## The main menu

Press Windows + Space. The menu contains:

- **Instructions:** the built-in help. You can hide this entry in Settings.
- **Edit Menu:** everything for adding and managing items, described below.
- **Your items.** Items in the Main category appear directly in the menu. Every other category appears as a submenu.
- **Exit:** closes Wayfinder Menu.

Use the arrow keys and Enter, or press the underlined letter of a command. In version 2.3.0 every command in the Edit Menu has its own letter.

### The tray icon

A single click on the Wayfinder Menu icon in the notification area opens the main menu. A right-click opens a second menu with Show Menu, Settings, Quick Reference, Help, Check for Updates, About Wayfinder Menu, Troubleshooting and Exit.

## Adding items

Open the main menu and choose **Edit Menu**, then **Add New Menu Item**, then the kind of item. Each one asks for a name to show in the menu and the category to put it in.

| Item | What it does | What you provide |
|---|---|---|
| Open Folder | Opens a folder in File Explorer | The folder |
| Open File | Opens a file with its usual program | The file |
| Add Website | Opens a web page in your browser | The address. If you leave out `https://`, Wayfinder Menu adds it. |
| Launch Email | Starts a new message in your email program | The recipient, and optionally a subject and body |
| Add Note | Shows text you want to keep handy | The text, typed in a multi-line editor |
| Send Keystroke | Types a key combination into the current window | The keys, chosen in the Keystroke Builder |
| Assign Hotkey | Starts a program or script from anywhere | A key combination and the program |
| Add Separator | Draws a dividing line between groups of items | Where to put it |

Two items in the same menu can share a name. The second is shown with "(2)" after it.

### Changing items later

When you have at least one item, the Edit Menu also offers:

- **Move Item to Category**
- **Remove Menu Item**
- **Manage Menu Order**
- **Edit Note Content**

## Menus for an app or website

Wayfinder Menu calls the app or website you are in the *context*. For a browser it uses the website's address, such as `github.com`. For everything else it uses the program, such as `winword.exe` for Microsoft Word.

1. Go to the app or website.
2. Press **Ctrl + Alt + N** to create a category for it.
3. Press **Ctrl + Alt + A** to add an item to that category.
4. From then on, press **Ctrl + Alt + M** while you are in that app or website to open only its items.

If you press Ctrl + Alt + M where no category exists yet, Wayfinder Menu asks whether to create one, add an item to a new one, or show the full menu.

The context menu also has **Add Item Here** and **Show All Items**.

## Categories

Open **Edit Menu**, then **Category Management**.

- **Add New Category**
- **Rename Category**
- **Delete Category.** If the category has items, Wayfinder Menu asks whether to move them to Main first.
- **List Categories**

The Main category cannot be deleted. A category with no items is not shown in the menu.

## Hotkeys for programs

Open **Edit Menu**, then **Hotkey Management**. The window lists each hotkey and the program it starts.

- **Add Hotkey:** build the key combination, then pick the program from the list of installed applications or browse to it.
- **Modify Selected:** change the keys or the program.
- **Delete Selected** and **Clear All.**

Hotkeys can start programs, shortcuts and scripts, including `.ahk`, `.bat`, `.cmd`, `.ps1`, `.vbs`, `.js` and `.py` files.

In version 2.3.0, changing one hotkey no longer stops the others from working.

## Auto strings

An auto string replaces a short trigger with longer text as you type. For example, typing `;sig` can insert your email signature.

Open **Edit Menu**, then **Auto Strings Management**. Type the trigger word and the replacement text, choose the options, and choose **Add**.

| Option | Effect |
|---|---|
| Normal | Expands after you type the trigger and then a space, Enter or punctuation |
| Immediate | Expands as soon as the trigger is typed |
| Case Sensitive | The trigger must be typed with the same capital letters |
| Inside Words | Expands even when the trigger is typed inside another word |
| Raw Text | Inserts the replacement exactly as written. Use this if the text contains characters such as `!`, `+`, `^`, `#` or braces. |
| No Backspace | Leaves the trigger in place and adds the replacement after it |
| Omit End Char | Does not type the space or punctuation that ended the trigger |

To change an auto string, select it in the list, edit it and choose **Update**.

## Quick Reference

Press **Ctrl + Alt + R** to see all of your hotkeys and auto strings in one window. Press Escape to close it.

## Settings

Open **Edit Menu**, then **Settings**, or right-click the tray icon and choose Settings.

- **Launch Hotkey:** the keys that open the main menu.
- **Built-in Hotkeys:** the four context and Quick Reference commands. Each has its own Change button, and **Reset All Four** restores the defaults.
- **Interface Options:** show or hide Instructions in the main menu, and turn the middle mouse button on or off.
- **Installation:** shows whether Wayfinder Menu is installed or portable and where its data is. From here you can turn the startup and desktop shortcuts on or off, install to Documents, switch to portable, or remove the shortcuts with **Uninstall Helpers**.

Choose **Save**. Wayfinder Menu restarts itself so the changes take effect.

## Updates

Wayfinder Menu checks for a new version a few seconds after it starts. When one is available, a window lists what has changed and offers three choices:

- **Update Now** downloads the new version, closes Wayfinder Menu, replaces the program and starts it again. Your items and settings are not changed. The previous program is kept beside the new one with `.previous` added to its name.
- **Remind Me Later** asks again in seven days.
- **Skip This Version** stays quiet until a newer version is released.

To check yourself, choose **Edit Menu**, then **Check for Updates**, or use the same command on the tray icon menu.

An update is installed only if it carries a valid code signature from EyeTech Analytics LLC. The script version does not replace itself. Its update window has an Open Download Page button instead.

If you download a newer program file and open it while an older copy is installed, Wayfinder Menu offers to update the installed copy.

## Your data files

| File | Contents |
|---|---|
| `menu_items.txt` | Your menu items, notes, keystrokes and separators |
| `categories.txt` | Your categories |
| `hotkeys.txt` | Your program hotkeys |
| `autostrings.txt` | Your auto strings |
| `settings.txt` | Your settings |

Each time a file changes, the previous copy is kept beside it with `.bak` added to the name.

### Back up or move to another computer

1. Copy the five `.txt` files from your data folder to a safe place.
2. On the new computer, install Wayfinder Menu and run it once.
3. Exit Wayfinder Menu, copy your files into its data folder, and start it again.

### Uninstall

1. Open Settings and choose **Uninstall Helpers** to remove the startup and desktop shortcuts.
2. Exit Wayfinder Menu.
3. Delete the `Wayfinder Menu` folder. Wayfinder Menu keeps nothing in the Windows registry.

## Screen reader and low vision notes

- Every Wayfinder Menu window can be reached with Alt + Tab.
- Windows use your Windows colors, including high contrast themes.
- Settings shows hotkeys in words, such as Ctrl+Alt+M.
- In the update window, focus starts in the list of changes so your screen reader can read it straight away.
- Windows + Space may already be used by Windows to switch keyboard layouts. If so, change the launch hotkey in Settings.
- The middle mouse button option takes over the middle button in every program. Turn it off in Settings if you use middle-click for other things.

## Troubleshooting

**The menu does not open.** Check that the Wayfinder Menu icon is in the notification area. Then check the launch hotkey in Settings; another program may be using the same keys.

**A hotkey does not work.** Open Hotkey Management and check that the program path is still correct. Try a different key combination in case another program uses it.

**Ctrl + Alt + M shows no items.** Create the category first with Ctrl + Alt + N, then add items with Ctrl + Alt + A.

**An auto string types the wrong characters.** Turn on Raw Text for that auto string.

**Items are missing after editing a file by hand.** Right-click the tray icon and choose **Troubleshooting**, then **Show File Contents** to look for a damaged line. The `.bak` file beside each data file holds the previous copy.

**Version 2.2.0 showed an error and closed when started.** That was a fault in the 2.2.0 program file. Download version 2.3.0.

The Troubleshooting menu also has **Reload All Data**, which reads the files again without restarting, and **Show Status**.

## Examples

**Everyday work.** Create a category named Work. Add your project folder, the document you are working on, your team's website and a note with meeting links. Give your main program a hotkey. Press Windows + Space, then W, to open the Work submenu.

**A different set for each app.** In Microsoft Word, press Ctrl + Alt + N, then Ctrl + Alt + A to add your templates folder and a note with your style rules. In your browser on your company's intranet, do the same for the pages you use most. Ctrl + Alt + M then gives you the right set wherever you are.

**Faster typing.** Add auto strings for your email signature, your address, and replies you send often. Use the Immediate option for triggers that start with a symbol, such as `;sig`.

**Repeated key sequences.** Add a Send Keystroke item for a sequence you use often, such as save followed by refresh.

**A toolkit on a USB drive.** Put the program on the drive, open it and choose portable mode. Your menu, hotkeys and auto strings travel with the drive.

## Help

- Email [wayfinder@eyetechanalytics.com](mailto:wayfinder@eyetechanalytics.com)
- Call [(859) 357-2940](tel:+18593572940)
- Source code and release notes on [GitHub](https://github.com/eyetechanalytics/Wayfinder)
