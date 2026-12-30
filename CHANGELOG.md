# Changelog

All notable changes to this project will be documented in this file.

## [Unreleased]

## [2.3.0] - 2026-12-30

### Changed

- **magic 2 is allowed: the range is `>=1.19.0 <3.0.0`.** Nothing changes for an app that stays on magic 1. An app that moves to magic 2 reads its upgrade guide first. (`pubspec.yaml`)

## [2.2.0] - 2026-12-25

### Added

- **`Pick.useCapture` puts the app's own camera screen behind `Pick.camera` and `Pick.recordVideo`.** `Pick.useCamera` covered photos only and asked for an `XFile`, so an app with `magic_camera` had to convert its `MagicFile` and still recorded videos through `image_picker`. `useCapture(photo:, video:)` takes a `MagicFile` for both; the video capture receives a `PickVideoRequest` with `preferredCamera` and `maxDuration`. Cancel, `onError` and `fallbackToGallery` work as before, and one left out stays with `image_picker`. `Pick.useCamera` is unchanged. The Pick guide has the recipe for `magic_camera`, which stays an optional companion. (`lib/src/facades/pick.dart`, `test/facades/pick_test.dart`, `README.md`, `llms.txt`, `doc/basics/pick.md`, `doc/guides/testing.md`, `skills/magic-picker/SKILL.md`)

### Changed

- **The type of a picked or saved file comes from `MagicFile.mimeTypeFor`, and `magic` 1.19.0 is required.** The package carried a table of its own beside the one in core. An `m4v` video now has a type too. (`lib/src/facades/pick.dart`, `lib/src/storage/magic_file_xfile.dart`, `pubspec.yaml`)

## [2.1.0] - 2026-12-23

### Added

- **`Pick.shareText` shares a text or a link through the system share sheet (#20).** An app no longer depends on `share_plus` itself for it. It takes an optional `subject` and `origin` (sent as `sharePositionOrigin`, which anchors the popover on an iPad and places the picker on a Mac). Closing the sheet completes normally and a platform failure throws, though the web, the macOS picker and the share UI of Windows 10 1809 and later report no failure. `Pick.fake()` records the shares in a `FakeShareSheet` (`assertSharedText`, `shared`) without a platform channel, and `Pick.unfake()` or `Magic.flush()` removes it. On Windows 10 1809 and later `share_plus` keeps the text, the subject and the files of a share until they are sent again, so there `shareText` and `Storage.download` send all three each time: a text shared after a download does not carry the downloaded file. (`lib/src/share_sheet.dart`, `lib/src/picker_service_provider.dart`, `lib/src/facades/pick.dart`, `lib/src/facades/fake_share_sheet.dart`, `lib/magic_picker.dart`, `test/facades/pick_share_test.dart`, `test/share_sheet_test.dart`, `README.md`, `llms.txt`, `doc/basics/pick.md`, `doc/guides/testing.md`, `skills/magic-picker/SKILL.md`)

## [2.0.0] - 2026-12-22

### BREAKING

- **`Pick.directory()` answers a `Future<Uri?>` instead of a path `String?`.** It called `FilePicker.getDirectoryPath()`, which `file_picker` 13.4.0 deprecated because on Android the path it answers is often not readable by the app. It now calls `FilePicker.pickDirectory()`: the `content://` tree uri the Storage Access Framework grants access through on Android, a `file` uri on the other platforms (read the path with `toFilePath()` after checking the scheme). On Android a failed pick now throws instead of answering `null`. A new `androidOptions` argument forwards a `FilePickerAndroidOptions` (from `android_file_picker`), so an app can ask for a lifetime or read-write grant instead of the default transient, read-only one. The `file_picker` floor moves to `^13.4.0`, the first version with `pickDirectory()`. (`lib/src/facades/pick.dart`, `pubspec.yaml`, `README.md`, `llms.txt`, `doc/basics/pick.md`, `skills/magic-picker/SKILL.md`)

  Upgrade a `Pick.directory()` call:

  ```dart
  // 1.x
  final String? path = await Pick.directory();

  // 2.0
  final Uri? directory = await Pick.directory();
  if (directory != null && directory.isScheme('file')) {
    final String path = directory.toFilePath(); // ends in a separator, unlike 1.x
  }
  ```

  On Android the uri is a `content://` tree that `dart:io` cannot open: read it with a Storage Access Framework package or your own platform channel.

### Added

- **`Pick.lost()` gives an app back the photo Android lost by closing it behind the camera or the gallery.** Before, the pick's `Future` never completed in the restarted app and `Pick` offered no way to reach the file `image_picker` had kept. `lost()` answers every recovered image and video as a `MagicFile` (empty when nothing was lost, and on every platform but Android, where the plugin is not called); a failure goes to `onError`, or is thrown without one. The data is handed out once, so call it once at start and remember in the app what the pick was for. (`lib/src/facades/pick.dart`, `test/facades/pick_test.dart`, `README.md`, `llms.txt`, `doc/basics/pick.md`, `skills/magic-picker/SKILL.md`)
- **`Pick.useCamera` lets an app capture `Pick.camera` photos with its own camera screen (#11).** On iOS `image_picker` opens `UIImagePickerController`, whose interface Apple supports in portrait only, so the `Pick.camera` screen could not turn landscape on an iPhone (a photo taken with the phone held sideways is still a landscape image). An app registers a `PickCameraCapture` (`Future<XFile?> Function(PickCameraRequest)`, built on a camera package of its choice) and keeps calling `Pick.camera`: the request carries `preferredCamera`, `maxWidth`, `maxHeight` and `imageQuality`, `null` is a cancel, and a throw takes the `onError` and `fallbackToGallery` path as before. `Pick.useCamera(null)` restores `image_picker`; `Pick.recordVideo` is unchanged. The docs state the portrait interface limit. (`lib/src/facades/pick.dart`, `test/facades/pick_test.dart`, `README.md`, `llms.txt`, `doc/basics/pick.md`, `doc/guides/testing.md`, `skills/magic-picker/SKILL.md`)
- **The barrel exports `AndroidOptions`, the type `Pick.directory` takes.** An app that wraps the call needs no import of `file_picker` for it. (`lib/magic_picker.dart`, `test/barrel_test.dart`, `README.md`, `llms.txt`, `doc/getting-started/installation.md`, `skills/magic-picker/SKILL.md`)

### Changed

- **The README shows the plugin's own logo instead of the Magic logo.** `.github/logo.png`, a 512 pixel PNG of the mark the docs site serves, replaces `.github/magic-logo.svg`. (`README.md`, `.github/`)

## [1.0.1] - 2026-11-15

### Changed

- `Storage.download` on Linux opens the save dialog with the file's bytes instead of a share sheet, because `share_plus` cannot share a file there.
- The package page is `https://anilcancakir.com/magic/picker` and the documentation links sit under `https://anilcancakir.com/magic/docs/picker`.
- The README now has a short `XFile` sample.

### Fixed

- `Storage.download` no longer throws on Linux.
- `Pick.image`, `Pick.images`, `Pick.camera`, `Pick.media`, `Pick.video` and `Pick.recordVideo` results now carry a MIME type on Android and iOS, derived from the file name, so `upload` sends a content type.
- The `Pick.camera` and `Pick.recordVideo` fallback and `onError` behaviour is now covered by tests.
- The picker docs now say `path` is a `blob:` URL for image picks on the web, and the README and installation page list the `dowel` dependency.
- The docs and the `Pick.saveFile` API comment no longer say the web answers a `blob` URI: on the web the browser downloads the file and `saveFile` answers `null`.
- The `MagicFile.path` description says the path is present when the platform gives one, instead of promising it on every mobile pick.
- The Windows note on `Storage.download` names what `share_plus` does on a Windows older than 10 version 1809: it throws `UnimplementedError` for any file.

## [1.0.0] - 2026-11-14

### Added

- **Initial release.** File and image picking for Magic apps, moved out of `magic` core.
- `Pick` facade: `image`, `images`, `media`, `video`, `camera`, `recordVideo`, `file`, `files`, `directory` and `saveFile`, each returning a `MagicFile`.
- `PickerServiceProvider`, which sets the share-sheet download handler so `Storage.download` works on mobile and desktop.
- `XFile.toMagicFile()` and `MagicFile.toXFile()` conversion extensions; `XFile` and `CameraDevice` are re-exported.
- A `dowel` plugin provider (`MagicPickerDowelProvider`) that `dart run magic:dowel plugin:install magic_picker` registers.
- Built on `file_picker` ^13.3.3, `image_picker` ^1.2.4, `share_plus` ^13.3.1 and `dowel` ^1.0.0. Requires Dart 3.13, Flutter 3.47 and `magic` ^1.0.0.
