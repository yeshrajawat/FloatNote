# FloatNote

A small floating button for your Mac that opens into a list of notes. Click it to open the list, and click it again to close it.

![FloatNote icon](icon.png)

## Why I made it

I wanted somewhere to write quick notes that was always on screen, whatever app I was using. I couldn't find a Mac widget that floated everywhere, opened with one click and closed with another.

I also kept forgetting the notes I had written. So FloatNote shows how many items are waiting, and opens itself every hour to remind you.

## How it differs from menu bar apps

Many quick-note apps live as a small icon in the menu bar at the top of the screen. FloatNote is a button that sits on top of your other windows.

| | Typical menu bar notes app | FloatNote |
|---|---|---|
| Where it lives | Fixed in the menu bar at the top | Anywhere on screen; drag it where you like |
| Full-screen apps | Usually hidden along with the menu bar | Designed to stay visible on top |
| Crowded menu bar | The icon can get lost or hidden | Doesn't use the menu bar |
| Seeing that you have notes | Often just a plain icon | Shows the number of items, with a moving red and blue outline |
| Remembering your notes | Usually up to you to open it | Opens itself every hour if the list isn't empty |

Menu bar apps vary, so some may do a few of these things too. If you want lots of notes, formatting or syncing between devices, a full notes app is a better choice. FloatNote keeps one short list, on one Mac.

## Using it

| To do this | Do this |
|---|---|
| Open or close the list | Click the button (Esc also closes it) |
| Move it | Drag the button |
| Add an item | Click **+**, or press Enter while typing in an item |
| Edit an item | Click its text |
| Delete an item | Click its trash icon |
| Bring back a deleted item | Click **Undo** or press Cmd-Z, before you close the list |
| Resize the list | Drag its edges |
| Stop the hourly reminder | Right-click the button and choose **Pause Reminders** |
| Stop it starting with your Mac | Right-click the button and choose **Open at Login** to clear the checkmark (it's on by default) |
| Quit | Right-click the button and choose **Quit FloatNote** |

The reminder comes an hour after you last closed the list, and doesn't interrupt your typing in other apps.

## Installing it

FloatNote needs macOS 13 or later. It has only been tested on macOS 27.3 with Apple silicon.

There are three ways to install it. Option 1 is the simplest. Use option 2 or 3 if you have an Intel Mac, want to change the code, or would rather not bypass the macOS security warning. FloatNote hasn't been tested on an Intel Mac.

### Option 1: download the app

For Macs with Apple silicon (M1 or later).

1. Download the `apple-silicon` zip from the [latest release](https://github.com/yeshrajawat/FloatNote/releases/latest) and unzip it.
2. Drag **FloatNote** into your Applications folder.
3. Open it. macOS will block it the first time, because the app isn't notarized by Apple. Close the message without moving the app to the Trash.
4. Go to **System Settings > Privacy & Security**, scroll down to the message about FloatNote, and choose **Open Anyway**.

The button appears near the right edge of the screen. FloatNote has no Dock icon, so look for the button.

### Before options 2 and 3

These build the app on your Mac. You need:

- Apple's Command Line Tools, which are free. The steps below cover installing them.
- An administrator account, because the app goes in the main Applications folder.
- A copy of this folder. On GitHub, choose **Code > Download ZIP** and unzip it, or run:

  ```sh
  git clone https://github.com/yeshrajawat/FloatNote.git
  ```

### Option 2: build it with Claude

1. Open Terminal and go to the folder. Type `cd ` with a space after it, drag the folder into the window, and press Return.
2. Start [Claude Code](https://claude.com/claude-code) by typing `claude`.
3. Paste this:

   ```text
   Install FloatNote from this folder. Read README.md, main.swift and build.sh first.
   Check that Apple's Command Line Tools are installed, and tell me how to install
   them if they aren't. Quit FloatNote if it's already running, run ./build.sh,
   open /Applications/FloatNote.app, and confirm that it's running.
   ```

You can ask Claude for changes the same way, such as "make the reminder every 30 minutes" or "change the outline to green".

### Option 3: build it manually

1. Open Terminal and install the Command Line Tools. If they're already installed, it will say so.

   ```sh
   xcode-select --install
   ```

2. Go to the folder. Type `cd ` with a space after it, drag the folder into the window, and press Return.

3. Build and install the app:

   ```sh
   ./build.sh
   ```

   If you see "permission denied", run `zsh build.sh` instead.

4. Open it:

   ```sh
   open /Applications/FloatNote.app
   ```

The button appears near the right edge of the screen. FloatNote has no Dock icon, so look for the button.

To update after changing the code, quit FloatNote, then repeat steps 3 and 4.

## Your data

Your items stay on your Mac, in `~/Library/Application Support/FloatNote/items.json`. FloatNote has no account and doesn't connect to the internet.

## Removing it

1. If **Open at Login** is on, right-click the button and turn it off.
2. Right-click the button and choose **Quit FloatNote**.
3. Move `FloatNote` from Applications to the Trash.
4. To delete your notes too, move the `~/Library/Application Support/FloatNote` folder to the Trash.

## Files

| File | What it is |
|---|---|
| `main.swift` | The whole app |
| `build.sh` | Builds the app and installs it in Applications |
| `Info.plist` | App name, version and settings |
| `AppIcon.icns` | The app icon |
| `icon.swift` | Draws the icon; run `swift icon.swift` to make it again |
| `icon.png` | The icon shown in this file |

To change how often the reminder opens, edit `reminderInterval` in `main.swift`. It's in seconds.

## License

[MIT](LICENSE)
