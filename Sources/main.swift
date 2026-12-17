// main: where the app starts.

import Cocoa

// Test mode: "HETextGrabber --read picture.png" prints the text and exits. Use --exact
// instead of --read to turn word correction off. It lets us
// check the text reading by itself, with no screen permission involved.
if CommandLine.arguments.count == 3, ["--read", "--exact"].contains(CommandLine.arguments[1]) {
    do {
        print(try TextReader.read(imageAt: URL(fileURLWithPath: CommandLine.arguments[2]),
                                  keepLineBreaks: true,
                                  correctWords: CommandLine.arguments[1] == "--read"))
        exit(0)
    } catch {
        print("Could not read that image: \(error.localizedDescription)")
        exit(1)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// .accessory means menu bar only: no Dock icon.
app.setActivationPolicy(.accessory)
app.run()
