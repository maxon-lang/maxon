# window

A window of the system that shows a moving picture. Maxon computes every pixel, and the system's own library shows them, called
through [foreign types](../../docs/LANGUAGE_REFERENCE.md#foreign-libraries).

| File | Holds |
|---|---|
| `main.maxon` | the events, the picture and the loop. It names no system |
| `check.maxon` | `window check` |
| `open.maxon` | the opening and the close of a window, alike on every system |
| `windows.maxon` | the calls to user32 and gdi32, and the window procedure |
| `linux.maxon` | the calls to libX11, and the function that it calls for an error |
| `macos.maxon` | the calls to AppKit, and the function that C calls for an event |
| `window.m` | AppKit behind a plain C interface, since its own is Objective-C |

## Build and run

Run these from the directory that holds `examples/`. A key makes the picture move the other way, and the close button ends the program.

| System | Needs | Run so far |
|---|---|---|
| Windows | Windows 10, version 1703, or later | on x64, Windows 11 |
| Linux | `libX11.so.6` and an X server with 24-bit colour, which `DISPLAY` names. A Wayland desktop has one in Xwayland | on x64, Ubuntu 22.04 under WSL, whose X server is Xwayland. On arm64, Ubuntu with the X server Xvfb, which shows its screen to nobody |
| macOS | the library of `window.m`, made by `clang` | on arm64 |

Not tried yet: a second screen of another scale, and on Linux and macOS a look at the picture by a person.

On Windows:

```powershell
maxon build examples/window
examples\window\window.exe
```

While you drag the window or its edge, Windows keeps the program in one call, and the picture stands still.

On Linux:

```bash
maxon build examples/window
examples/window/window
```

Where `libX11.so.6` is not there, the program names the package that has it. Where no X server answers, it says at which `DISPLAY`.

On macOS, make the library of `window.m` first. `clang` comes with Apple's command line tools, which
`xcode-select --install` installs where the shell finds no `clang`.

```bash
clang -dynamiclib -fobjc-arc -O2 -framework AppKit -framework QuartzCore examples/window/window.m -o examples/window/libwindow.dylib
maxon build examples/window
examples/window/window
```

The program looks for `libwindow.dylib` beside itself and then in the current directory. Where it is in neither, or lacks a
function, the program says so, prints the `clang` command and exits with 1.

A target without foreign calls, `wasm32-wasi`, has no window: the program says so and exits with 1.

## How it ends

| What happens | What the program does |
|---|---|
| the close button; Quit in the Dock on macOS; a log-off on Windows, where that leaves it the time | it closes the window and exits with 0 |
| the X server ends, or cuts the program off, as `xkill` has it do | Xlib ends the library, so the program says that the window was lost and exits with 1 |

On macOS a log-out quits every program, and the answer that lets this one close by itself stops the log-out: the window is gone, and
the person logs out once more.

## window check

`window check` opens a small window behind the others for about a second, without taking the keyboard. It tries every
call and prints what came back, the same on every run and every system:

```text
open 640x400: resized 640x400 pixels
draw: 60 frames
read back: 640x400 pixels as drawn
post 1: posted 1
post 2: posted 2
post 3: posted 3
resize 480x320: resized 480x320 pixels
close: closed
```

For `read back` it draws a picture in which swapped rows, columns or colours show, reads the window's own pixels, and compares every one
with what Maxon drew. It reads no pixel of the screen, so it needs no permission to record it, and other windows may cover this one.
What the system does with the window's pixels afterwards, on their way to the screen, it does not see:

| System | What is read |
|---|---|
| Windows | the window's surface, through its device context. The desktop is composed from it |
| Linux | the window in the X server, which is asked to keep what other windows cover |
| macOS | the window's layer, which Core Animation renders again into a bitmap. The window server renders it for the screen |

Where the system refuses a call, it prints the call and the system's reason, and where an event does not come within three seconds, it
prints what came instead. Where pixels differ, it prints how many, and the first with its place, its colour and the one that was
due. All exit with 1.
