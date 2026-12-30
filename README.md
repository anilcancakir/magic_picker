<p align="center">
  <img src="https://raw.githubusercontent.com/anilcancakir/magic_picker/master/.github/logo.png" width="120" alt="Magic Picker logo" />
</p>

<h1 align="center">Magic Picker</h1>

<p align="center">
  <strong>Pick a file, an image or a video and get a <code>MagicFile</code> back.</strong><br/>
  The <code>Pick</code> facade for Magic apps opens the gallery, camera, file dialog and save dialog on every platform and shares a text through the share sheet, and <code>PickerServiceProvider</code> lets <code>Storage.download</code> open the share sheet on mobile, macOS and Windows and the save dialog on Linux.
</p>

<p align="center">
  <a href="https://pub.dev/packages/magic_picker"><img src="https://img.shields.io/pub/v/magic_picker.svg" alt="pub package"></a>
  <a href="https://github.com/anilcancakir/magic_picker/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/anilcancakir/magic_picker/ci.yml?branch=master&label=CI" alt="CI"></a>
  <a href="https://codecov.io/gh/anilcancakir/magic_picker"><img src="https://codecov.io/gh/anilcancakir/magic_picker/graph/badge.svg" alt="codecov"></a>
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://pub.dev/packages/magic_picker/score"><img src="https://img.shields.io/pub/points/magic_picker" alt="pub points"></a>
</p>

<p align="center">
  <a href="https://anilcancakir.com/magic/docs/picker">Documentation</a> ·
  <a href="https://pub.dev/packages/magic_picker">pub.dev</a> ·
  <a href="https://github.com/anilcancakir/magic_picker/issues">Issues</a>
</p>

## At a glance

| Fact | Value |
|---|---|
| Package | [`magic_picker`](https://pub.dev/packages/magic_picker) |
| Install | `flutter pub add magic_picker`, then `dart run magic:dowel plugin:install magic_picker` |
| Import | `package:magic_picker/magic_picker.dart` |
| Entry points | `Pick` (facade), `FakeShareSheet` (what `Pick.fake` returns), `PickerServiceProvider` (wiring, download handler), `XFile.toMagicFile()` and `MagicFile.toXFile()` (extensions); re-exports `XFile`, `CameraDevice` and `AndroidOptions` |
| Platforms | Android, iOS, web, macOS, Windows and Linux. The camera on desktop needs a capture registered with `Pick.useCapture` or a custom `image_picker` delegate; `Pick.directory` is not available on the web. |
| Requires | Dart >=3.13, Flutter >=3.47, `magic` >=1.19.0 <3.0.0 |
| Dependencies | `magic`, `dowel` (runs the installer), `file_picker`, `image_picker`, `share_plus` |
| License | MIT |

## Install

```bash
flutter pub add magic_picker
dart run magic:dowel plugin:install magic_picker
```

The installer registers `PickerServiceProvider` in the `providers` list of `lib/config/app.dart`. It publishes no config: `Pick` needs no settings.

## Pick

Open a picker and store the result.

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> main() async {
  final image = await Pick.image(maxWidth: 1024, imageQuality: 85);
  if (image == null) return; // The user cancelled.

  await image.store('avatars/profile.jpg');
}
```

| Member | Returns | Meaning |
|--------|---------|---------|
| `Pick.image`, `Pick.media`, `Pick.video` | `Future<MagicFile?>` | One image, one image or video, one video from the gallery. |
| `Pick.images` | `Future<List<MagicFile>>` | Several images; empty on cancel. |
| `Pick.camera`, `Pick.recordVideo` | `Future<MagicFile?>` | A photo or a recording; `fallbackToGallery` and `onError` handle a refused permission. |
| `Pick.useCapture({photo, video})` | `void` | Takes the photos of `Pick.camera` and the videos of `Pick.recordVideo` with the app's own camera screen, for example the one of [`magic_camera`](https://pub.dev/packages/magic_camera) ([recipe](doc/basics/pick.md#your-own-camera)). On iPhone the system picker's interface is portrait only. |
| `Pick.useCamera(capture)` | `void` | The same for photos alone, with a capture that answers an `XFile`. |
| `Pick.lost` | `Future<List<MagicFile>>` | The photos and videos of a pick Android lost by closing the app behind the camera; call once at start. Empty on other platforms. |
| `Pick.file`, `Pick.files` | `Future<MagicFile?>`, `Future<List<MagicFile>>` | One or several files, optionally filtered by `extensions`. |
| `Pick.directory` | `Future<Uri?>` | A directory: a `content://` tree uri on Android, a `file` uri elsewhere; not on the web. |
| `Pick.saveFile` | `Future<Uri?>` | Writes bytes through the save dialog; the `Uri` is a `file` uri on desktop and iOS, and on Android only the path part of the document uri, with no scheme; on the web it answers `null` after a browser download. |

A cancelled pick answers `null` (a list: empty), never an error. File contents are read on demand, not at pick time.

## Share

Share a text or a link through the system share sheet.

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> invite() async {
  await Pick.shareText('https://example.com/@me');
}
```

Pass `origin` (the rect of the tapped control) so the sheet anchors to it on an iPad, and `subject` for a share that becomes an email. Closing the sheet completes normally and a platform failure throws, though the web, the macOS picker and the share UI of Windows 10 1809 and later report no failure. Linux and older Windows open a `mailto:` link, as the web does where the browser cannot share. In a test, `Pick.fake()` records the shares without a platform channel. The [Pick guide](doc/basics/pick.md#sharing-text) has the platform table.

## Download

`Storage.download` needs a handler on mobile and desktop, and `PickerServiceProvider` installs it.

```dart
import 'package:magic/magic.dart';

Future<void> main() async {
  await Storage.download('reports/2024.pdf', name: 'Annual Report.pdf');
}
```

| Platform | What happens |
|----------|--------------|
| Android, iOS, macOS and Windows | `PickerServiceProvider.boot()` sets `LocalAdapterContract.downloadHandler`; the file opens in the share sheet. |
| Linux | The same handler opens the save dialog with the file's bytes, because `share_plus` cannot share a file on Linux. |
| Web | A browser download. The handler is ignored. |
| Mobile or desktop without the plugin | `download` throws `UnsupportedError`, naming `magic_picker`. |

## XFile

Convert a picked `XFile` to a `MagicFile` and back.

```dart
import 'package:magic/magic.dart';
import 'package:magic_picker/magic_picker.dart';

Future<void> roundTrip(XFile picked) async {
  final MagicFile file = await picked.toMagicFile();
  print('${file.name}: ${file.size} bytes');

  final XFile xFile = await Future.value(file.toXFile());
  print(xFile.name);
}
```

`toMagicFile()` is a `Future` everywhere. `toXFile()` is synchronous on mobile and desktop, where it wraps the path, and a `Future` on the web, where it reads the bytes first. It throws `UnsupportedError` for a file with no path (IO) or no bytes (web).

## For AI coding agents

Rules for an agent writing code against this package. Each one is a mistake that costs a user a crash or a silent no-op.

| Do | Because |
|----|---------|
| Import only `package:magic_picker/magic_picker.dart` | Everything under `src/` is private; the barrel also exports `XFile`, `CameraDevice` and `AndroidOptions`. |
| Register `PickerServiceProvider` in `lib/config/app.dart` | It is not auto-registered, and without it `Storage.download` throws on mobile and desktop. |
| Treat a `null` or empty result as a cancelled pick | Cancelling is not an error. `Pick.saveFile` on the web is the exception: `null` there is the normal answer once the browser was asked to download, and it cannot tell a finished save from a cancelled save prompt. |
| Pass `onError` or `fallbackToGallery` to `Pick.camera` and `Pick.recordVideo` | Otherwise a refused camera permission rethrows. |
| Read `savedTo.scheme` before `toFilePath()` on a `Pick.saveFile` result | Only `file` uris are paths you can open; Android answers the document uri's path part with no scheme, and the web answers `null` after a browser download. |
| Share text with `Pick.shareText` and pass `origin` on an iPad | No direct `share_plus` dependency is needed, and without `origin` the iPad popover points at the centre of the screen. |
| `await` `toXFile()` in code that also builds for the web | It is a `Future` there and synchronous elsewhere. |
| Do not pass `withData` to `Pick.file` or `Pick.files` | The parameter no longer exists; call `readAsBytes` on the result. |
| In a test, reset `LocalAdapterContract.downloadHandler` to `null` in `tearDown` | It is a static that `Magic.flush()` does not clear. |

## Dependencies

`magic` for the container, `MagicFile`, `Storage` and the service provider base class; `image_picker` for the gallery and camera; `file_picker` for files, directories and the save dialog; `share_plus` for the share sheet; dowel to run the installer through `dart run magic:dowel`.

## Links

- [Documentation](https://anilcancakir.com/magic/docs/picker/getting-started/installation): installation, `Pick`, `XFile` conversion, download and testing
- [API reference](https://pub.dev/documentation/magic_picker/latest/)
- [llms.txt](llms.txt) and the [agent skill](skills/magic-picker/SKILL.md) for AI coding agents: `npx skills add anilcancakir/magic_picker`
- [Changelog](CHANGELOG.md)
- [Report an issue](https://github.com/anilcancakir/magic_picker/issues)
- [Security policy](SECURITY.md)

## License

MIT, see [LICENSE](LICENSE). Built by [Anılcan Çakır](https://anilcancakir.com).
