# HE TextGrabber

A small Mac menu bar app that copies text from anything on your screen: images, videos, PDFs, or apps that won't let you select text.

1. Press **Control + Shift + 2** (you can change this)
2. Drag a box around the text (Escape cancels)
3. Paste it wherever you need it

It reads QR codes too. Text reading uses Apple's Vision framework and happens entirely on your Mac. The temporary screenshot is deleted right after it is read.

## Install

You need macOS 13 or later and Apple's command line tools (`xcode-select --install`).

```bash
git clone https://github.com/humanear/he-textgrabber.git
cd he-textgrabber
./build.sh
```

This installs the app in `~/Applications` and starts it. The first time you capture, macOS asks for Screen Recording permission. Turn on HE TextGrabber in System Settings, then quit and reopen the app.

## Menu

- **Change Shortcut**: press the keys you want. It needs at least two of Control, Option, Shift, and Command, including Control or Command
- **Keep Line Breaks**: turn off to join everything into one paragraph
- **Correct Words**: helps with sentences. Turn it off for part numbers, license keys, and code
- **Play Sound**: the icon also shows a checkmark or an X
- **Start at Login**: off until you turn it on

## Good to know

- Letters and numbers that look alike, such as O and 0, can still be mixed up. Double-check serial numbers and keys.
- Handwriting, tables, and side-by-side columns are less reliable than plain printed text.
- macOS asks for permission again after a rebuild unless you sign with your own certificate (see the notes in `build.sh`). If it looks enabled but doesn't work, run `tccutil reset ScreenCapture com.humanear.textgrabber` and allow it again.

## Files

| File | What it does |
|---|---|
| `Sources/main.swift` | Starts the app |
| `Sources/AppDelegate.swift` | Menu and capture steps |
| `Sources/TextReader.swift` | Reads text and QR codes from a picture |
| `Sources/HotKey.swift` | The keyboard shortcut and its rules |
| `Sources/ShortcutWindow.swift` | The window for changing the shortcut |
| `build.sh` | Builds and installs |

To test text reading without capturing the screen:

```bash
"build/HE TextGrabber.app/Contents/MacOS/HETextGrabber" --read picture.png
```

Use `--exact` instead of `--read` to test with Correct Words off.

## License

MIT. See [LICENSE](LICENSE).
