# window

A window of the system that shows a moving picture. Maxon computes every pixel, and the system's own library shows them, called
through [foreign types](../../docs/LANGUAGE_REFERENCE.md#foreign-libraries). It opens its window on macOS; on any other target it
says that it opens none.

| File | Holds |
|---|---|
| `main.maxon` | the events, the picture and the loop. It names no system |
| `check.maxon` | `window check` |
| `macos.maxon` | the calls to AppKit, and the function that C calls for an event |
| `window.m` | AppKit behind a plain C interface, since its own is Objective-C |

## Build and run

Run these from the directory that holds `examples/`.

On macOS, make the library of `window.m` first. `clang` comes with Apple's command line tools, which
`xcode-select --install` installs where the shell finds no `clang`.

```bash
clang -dynamiclib -fobjc-arc -O2 -framework AppKit -framework QuartzCore examples/window/window.m -o examples/window/libwindow.dylib
maxon build examples/window
examples/window/window
```

A key turns the picture round, and the close button ends the program.

The program looks for `libwindow.dylib` beside itself and then in the current directory. Where it is in neither, or lacks a
function, the program says so, prints the `clang` command and exits with 1.

## window check

`examples/window/window check` opens a small window behind the others for about a second, without taking the keyboard. It tries every
call and prints what came back, the same on every run:

```text
open 640x400: resized 640x400 pixels
draw: 60 frames
post 1: posted 1
post 2: posted 2
post 3: posted 3
resize 480x320: resized 480x320 pixels
close: closed
```

It exits with 1 where an event does not come, and names it.
