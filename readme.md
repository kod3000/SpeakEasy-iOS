# Speak Easy

Speak Easy reads your PDFs aloud. Add a paper, a manual or a book, then listen anywhere, even with the screen locked.

![Speak Easy](/assets/text-sm.webp)

## Features

- **Add PDFs** from the Files app, from a web link, or from any app's Share sheet ("Open in Speak Easy"). Every PDF is kept on the device, so listening works offline.
- **Listen view**: the page's text as sentences, with the spoken word highlighted and the view following along. Tap any sentence to read from there.
- **Page view**: the PDF itself, with the sentence being read highlighted on the page.
- **Reads like a person would**: lines rejoined, hyphenated words mended, page numbers skipped, and citation markers such as `[4]` left out (optional).
- **Player**: skip by sentence, jump to any page, speeds from 0.5× to 3×, and a sleep timer (minutes or end of page).
- **Keeps listening in the background**, with lock screen and Control Center controls, and pauses for calls or when headphones are unplugged.
- **Remembers your place** in every document, shown as progress in the library.
- **Voices**: picks a voice that matches each document's language, or choose any installed voice, including Enhanced and Premium ones.

## Requirements

- iOS 17.0 or later, iPhone and iPad
- Xcode 26 or later to build

## Building

The Xcode project is generated from `SpeakEasy/project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
cd SpeakEasy
xcodegen generate
open SpeakEasy.xcodeproj
```

The app has no third-party dependencies.

## Tests

```sh
cd SpeakEasy
xcodebuild -project SpeakEasy.xcodeproj -scheme SpeakEasy \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' test
```

- `SpeakEasyTests`: text cleaning, sentence splitting, text alignment, link checks, storage and settings (Swift Testing).
- `SpeakEasyUITests`: the empty library, reading and pausing in both reader modes.
- `ScreenshotUITests` captures the App Store screenshots from sample documents. It runs only when
  `TEST_RUNNER_SPEAKEASY_SCREENSHOT_DIR=/some/folder` is passed to `xcodebuild`.

## How it is built

| Folder | What it holds |
|---|---|
| `App/` | App entry point; sample documents for tests (debug builds only) |
| `Library/` | The SwiftData model, file storage, downloads and imports |
| `Speech/` | Text cleaning, sentence splitting, voices, and `SpeechController`, which drives AVSpeechSynthesizer, the audio session, Now Playing and the sleep timer |
| `Views/` | SwiftUI screens: library, reader (Listen and Page), player, settings |

## Privacy

Speak Easy collects no data. PDFs stay on your device; the app only goes online to download a PDF from a link you enter.

## Feedback

Questions, ideas or problems: [kod3000@gmail.com](mailto:kod3000@gmail.com), or the support page at https://apps.kod.systems/app/speakeasy/support.

## License

MIT. See [LICENSE](LICENSE).
