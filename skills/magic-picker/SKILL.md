---
name: magic-picker
description: "Pick files, images and videos in a Magic app with the Pick facade and route Storage.download through PickerServiceProvider."
version: 2.3.0
when_to_use: "Use when code imports package:magic_picker or touches Pick, FakeShareSheet, PickerServiceProvider, toMagicFile or toXFile, or shares a text."
---

# magic_picker

File and image picking for a Magic app. The `Pick` facade opens the gallery, camera and file dialog and answers with core's `MagicFile` (a `null` or an empty list when the user cancels); its directory and save dialogs answer a `Uri?`, and `Pick.shareText` shares a text through the share sheet. `PickerServiceProvider` sets `LocalAdapterContract.downloadHandler` in `boot()`, so `Storage.download` opens the share sheet on mobile, macOS and Windows and the save dialog on Linux. `XFile.toMagicFile()` and `MagicFile.toXFile()` convert between the two file types.

This skill covers `magic_picker` only. The Magic framework itself (container, `Storage`, `MagicFile`, `Http`, config) is the `magic-framework` skill.

## Install

```bash
flutter pub add magic_picker
dart run magic:dowel plugin:install magic_picker
```

Requires Dart >=3.13, Flutter >=3.47 and `magic` >=1.19.0 <3.0.0. The installer registers `PickerServiceProvider` in `lib/config/app.dart` and publishes no config. Import only the barrel, `package:magic_picker/magic_picker.dart`, which also exports `XFile`, `CameraDevice` and `AndroidOptions`. The app owns the platform permissions: the photo library and camera usage descriptions in `Info.plist` and the file-access entitlements on macOS.

## Pick rules

1. Treat `null` (and an empty list from `images` and `files`) as a cancelled pick and return early. Cancelling is not an error. The exception is `Pick.saveFile`: on the web it answers `null` once the browser was asked to download, which says nothing about whether the user saved or cancelled, so do not treat it as cancellation or as a confirmed save.
2. Give `Pick.camera` and `Pick.recordVideo` an `onError`, `fallbackToGallery: true`, or both. With neither, a refused camera permission rethrows. With `onError` alone the call answers `null`.
   On iOS `Pick.camera` opens `UIImagePickerController`, whose interface stays portrait in a landscape app (the photo still follows how the phone is held). For a landscape camera screen (or any camera screen of the app's own), register `Pick.useCapture(photo: (PickCameraRequest request) async => ..., video: (PickVideoRequest request) async => ...)` once from a provider's `boot()`: each answers a `MagicFile`, `null` for a cancel, and a throw takes the same `onError` and fallback path. One left out stays with `image_picker`, so `Pick.useCapture()` restores both. `Pick.useCamera(capture)` sets the photo alone with a capture that answers an `XFile` (the `camera` package).
   With `magic_camera` the captures open its `CameraPage` through `Camera.open`; the whole recipe is in the Pick guide (`doc/basics/pick.md`, "Your Own Camera"). Import it with `hide CameraDevice`, because both packages export that name. It adds `CAMERA` to the Android manifest, and `image_picker` then asks for that permission too.
3. Pass `extensions` without the dot (`['pdf']`). Do not pass `withData` to `Pick.file` or `Pick.files`; it no longer exists. Bytes load on demand through `readAsBytes`.
4. `Pick.directory` returns a `Uri?`, not a path: the `content://` tree uri on Android (which `dart:io` cannot open), a `file` uri elsewhere. Call `toFilePath()` only after checking the scheme; its result ends in a separator. It is not available on the web. A failed pick throws on Android and can answer `null` on the other platforms, like a cancel. The Android grant is transient and read only unless `androidOptions` passes a `FilePickerAndroidOptions` (from `android_file_picker`) asking for a lifetime or read-write grant.
5. `Pick.saveFile` requires `fileName` and `bytes` and answers a `Uri`. Check `scheme == 'file'` before `toFilePath()`: Android answers the document uri's path part with no scheme, and the web answers `null` after a browser download.
6. `MagicFile.size` is filled for every pick, but a file removed after the pick leaves `null` or `0`. Treat both as unknown when enforcing an upload limit.
7. `MagicFile` lives in `package:magic/magic.dart`; import it when you name the type.
8. Android may close the app behind the camera or gallery, and the pick's `Future` then never completes. Call `Pick.lost(onError: ...)` once at start, after the first frame and before any other pick (a camera result is saved only after a media scan, so an empty answer can be too early; asking again before the next pick is safe): the plugin hands the lost files out once. It does not say what they were picked for, so persist that before opening a picker. It is empty on iOS, web and desktop, and does not recover `file`, `files` or what a `useCapture` or `useCamera` capture built on another package took. Without `onError` a failure is thrown. An empty list can also mean the lost pick had failed: `image_picker_android` 0.8.13 drops that result.

## Share rules

1. Share a text or a link with `Pick.shareText(text, subject: ..., origin: ...)`; do not add `share_plus` to the app for it.
2. Pass `origin`, the global rect of the tapped control: an iPad needs it to anchor the popover, otherwise it points at the centre of the screen.
3. A completed call says nothing about delivery: a closed sheet completes too. A platform failure throws, so `try` it where the user needs telling; the web, the macOS picker and the share UI of Windows 10 1809 and later report none.
4. Linux and older Windows have no sheet and open a `mailto:` link, and so does the web where the browser cannot share.
5. An empty text throws an `ArgumentError`.

## Download rules

1. Register `PickerServiceProvider`. Without it, `Storage.download` on mobile and desktop throws `UnsupportedError` naming `magic_picker`. The web ignores the handler and downloads through the browser.
2. On Linux `share_plus` cannot share a file, so the handler opens the save dialog with the file's bytes instead of a share sheet; expect a dialog there, not a sheet.
3. The handler is a static (`LocalAdapterContract.downloadHandler`). Assign your own after `Magic.init` has finished, because `boot()` overwrites it.
4. `PickerServiceProvider(app, share: ...)` replaces the share sheet; use it in tests only. It is never called on Linux.

## XFile rules

1. `toXFile()` is synchronous on mobile and desktop and a `Future<XFile>` on the web. In code that builds for both, wrap it in `Future.value` or `await` it.
2. It throws `UnsupportedError` for a `MagicFile` with no `path` on IO, and with no bytes on the web.

## Recipes

Pick an image and store it:

```dart
import 'package:magic_picker/magic_picker.dart';

Future<String?> chooseAvatar() async {
  final image = await Pick.image(maxWidth: 512, imageQuality: 80);
  if (image == null) return null;

  return image.store('avatars/profile.jpg');
}
```

Take a photo, falling back to the gallery:

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> takePhoto() async {
  final photo = await Pick.camera(
    fallbackToGallery: true,
    onError: (Object error) => print('Camera failed: $error'),
  );

  print(photo?.name);
}
```

Share a stored file:

```dart
import 'package:magic/magic.dart';

Future<void> export() {
  return Storage.download('reports/2024.pdf', name: 'Annual Report.pdf');
}
```

## Testing

No mocking library is needed. In `setUp()` call `MagicApp.reset()` and `Magic.flush()`. Boot the provider by hand with a recording callback, `await PickerServiceProvider(Magic.app, share: (params) async => shared.add(params)).boot()`, then call the handler or `Storage.download`. `LocalAdapterContract.downloadHandler` and the `Pick.useCapture` captures are statics that `Magic.flush()` does not clear: in `tearDown()` set the first to `null` and call `Pick.useCapture()`. Fake the camera with `Pick.useCapture(photo: (request) async => file)`. Fake the other pickers by replacing `ImagePickerPlatform.instance` and `FilePickerPlatform.instance` and restoring the originals afterwards. For `Pick.shareText`, call `final sheet = Pick.fake()` and assert with `sheet.assertSharedText((text) => ...)` or `sheet.shared`; pass `Pick.fake((params) async => throw ...)` to fake a failed sheet. `Magic.flush()` removes that fake. The IO form of `toXFile` runs on the VM; the web form needs `flutter test --platform chrome`.
