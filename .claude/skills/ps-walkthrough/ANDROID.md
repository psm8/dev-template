# Filming an Android app

The scene script stays in Node: Playwright's Android driver taps, types and checks, and Android's `screenrecord` films. The driver is experimental, so pin its version.

## Phone

- Use an emulator made for walkthroughs, with its own name and port. Pass that serial to every `adb` and driver call, and refuse a serial that does not start with `emulator-`: a scene clears the app's data, and `adb` also connects to real phones on the same Wi-Fi by itself.
- A CI runner with KVM is the default place. On a developer's machine, first check for free CPU and about 10 GB of free disk, and leave emulators of other sessions alone.
- Install the release build type signed with the debug key.
- Set `hw.keyboard=yes` in the emulator's `config.ini` and `show_ime_with_hard_keyboard` to `0`: the on-screen keyboard covers and moves the buttons a scene taps.

## Start

Clear the app's data, open the app, then wait for its first text. That first wait also starts the driver, which takes up to 40 seconds on a new emulator, so give it its own long limit. Opening the app sometimes hangs: put a time limit on every `adb` call and try the start up to three times. Only the start is tried again. A failed scene stays failed.

## Scene

- Find things by the text or description a user perceives. After each step wait for something on the next screen, then act.
- On failure save a screenshot. A second `uiautomator` cannot run beside the driver.
- A service with a fixed address in the app cannot be faked from outside. Use data created in the app.

## Film

- Start `screenrecord` when the app is ready for the scene, stop it with `pkill -INT screenrecord`, wait for it to end, then pull the file. It stops by itself after 3 minutes.
- It writes a frame only when the screen changes. Hold the last frame (`tpad=stop_mode=clone` in ffmpeg) until the speech ends, or the result is cut off.
- Turn on `show_touches`.
- Save the time of each caption during the scene. Add captions and voice afterwards on a machine that has the voice, with the captions under the picture.
