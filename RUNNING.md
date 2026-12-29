# Running the game

| | How | Tried? |
|---|---|---|
| Linux | From Godot, or an exported program | Exported and started (x86_64) |
| Windows | From Godot, or an exported program | Exported, not started on a real PC |
| macOS | From Godot, or an exported app | Exported, not started on a real Mac |
| Xbox | In the console's Edge browser | Web version played in desktop Chromium, not on an Xbox |
| Switch | No simple way yet, see below | No |

## From Godot (easiest, any computer)

1. Download **Godot 4.8** (the standard version, not .NET) from
   [godotengine.org](https://godotengine.org/download/) or from its
   [4.8-stable release](https://github.com/godotengine/godot/releases/tag/4.8-stable):

   | Computer | File |
   |---|---|
   | Windows | `Godot_v4.8-stable_win64.exe.zip` (ARM: `windows_arm64.exe.zip`) |
   | Mac with Apple silicon (M1 and later) | `Godot_v4.8-stable_macos.arm64.zip` |
   | Mac with an Intel processor | `Godot_v4.8-stable_macos.x86_64.zip` |
   | Linux | `Godot_v4.8-stable_linux.x86_64.zip` (ARM: `linux.arm64.zip`) |

2. Get this project: `git clone`, or **Code > Download ZIP** on GitHub, then unpack it.
3. Start Godot, choose **Import**, pick the project's `project.godot`, and open it. The first time
   takes a little longer.
4. Press **F5** (on a Mac **Cmd+B**), or the play button at the top right.

From a terminal in the project folder, with `godot` being wherever you unpacked it:

    godot --path . --import     # once, and after getting new files
    godot --path .

If the picture is black or the game won't start on an older graphics card, use OpenGL:

    godot --path . --rendering-method gl_compatibility

If it runs slowly, try these under **Settings**, in the main menu or the pause menu: a lower 3D
resolution, then shadows, smooth edges, and grass and stones off.

An Xbox, PlayStation or Switch controller can be plugged in or paired at any time. The controls are
in the [README](README.md#controls).

## As a program without Godot

`export_presets.cfg` has presets for Windows, macOS, Linux and the web.

1. In Godot: **Editor > Manage Export Templates > Download and Install** (once, over 1 GB).
2. **Project > Export**, choose a preset, **Export Project**. Or in a terminal, after making the
   folder:

       mkdir -p build/windows build/macos build/linux build/web
       godot --headless --path . --export-release Windows
       godot --headless --path . --export-release macOS
       godot --headless --path . --export-release Linux
       godot --headless --path . --export-release Web

Everything ends up in `build/`, which git ignores. All four can be made on any of the three systems.

- **Windows**: copy `skarnhold.exe` anywhere and run it. It isn't signed, so SmartScreen may warn:
  **More info > Run anyway**.
- **macOS**: unpack `skarnhold.zip` and open the app. It isn't notarized, so macOS blocks it the
  first time: **System Settings > Privacy & Security > Open Anyway**.
- **Linux**: `chmod +x skarnhold.x86_64`, then run it.

## Xbox

**In the browser, free.** Export the `Web` preset, then on the computer:

    cd build/web
    python3 -m http.server 8000      # Windows: py -m http.server 8000

Open `http://<the computer's address>:8000` in Edge on the Xbox, both on the same network.
`ipconfig` (Windows), `ipconfig getifaddr en0` (Mac) or `hostname -I` (Linux) shows the address. It
needs no account and no HTTPS. What to expect:

- Start with a small map. The web version uses one processor core, a simpler renderer, and whatever
  memory the console gives its browser.
- Edge may keep some controller buttons for itself. A mouse and keyboard on the Xbox avoid that.

**From the computer.** Run the game on a PC and stream it to the console or television. This has
full speed and needs nothing from the game.

**As an installed game.** Godot has no export for the kind of app (UWP) that an ordinary Xbox runs
in Developer Mode. A real Xbox version needs Microsoft's approval as a console developer
(ID@Xbox), their private development kit, and Godot's console templates.

## Nintendo Switch

There is no way to simply load the game onto an ordinary Switch.

- **Officially**: Nintendo has to approve you as a developer, which gives access to their
  development kit and hardware. Godot's console templates are only shared with approved developers.
  In December 2026 W4 Games gave its console technology to the Godot Foundation, which expects
  Xbox Series and PlayStation 5 first and is still working on the Switch.
- **Homebrew**: needs a modified console, which breaks Nintendo's terms and can get it banned from
  online services. The known open Godot port is for Godot 3, which can't open this project.
- **Practical**: a handheld PC such as a Steam Deck runs the Linux or Windows version, with the same
  gamepad controls.

The game stays ready for it: everything works on a gamepad, and it uses the Mobile renderer. How it
performs on hardware that slow is unknown.
