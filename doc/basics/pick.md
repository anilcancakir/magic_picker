# Pick

Open the system gallery, camera, file dialog and save dialog through the `Pick` facade and get a `MagicFile` back on every platform, or share a text through the share sheet.

- [Basic Usage](#basic-usage)
- [Quick Reference](#quick-reference)
- [Images](#images)
- [Camera](#camera)
- [Your Own Camera](#your-own-camera)
- [Video](#video)
- [Lost Photos on Android](#lost-photos-on-android)
- [Files](#files)
- [Saving a File](#saving-a-file)
- [Sharing Text](#sharing-text)
- [Working with the Result](#working-with-the-result)
- [Platform Support](#platform-support)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> main() async {
  final image = await Pick.image(maxWidth: 1024, imageQuality: 85);
  if (image == null) return; // The user cancelled.

  print('${image.name}: ${image.size} bytes');
  await image.store('avatars/profile.jpg');
}
```

`Pick` is a static facade over `image_picker` and `file_picker`. Every picker that returns a file answers with a `MagicFile` from core, or `null` (a list: empty) when the user cancels, so a cancelled pick is never an error.

<a name="quick-reference"></a>
## Quick Reference

| Member | Returns | Meaning |
|:-------|:--------|:--------|
| `Pick.image({maxWidth, maxHeight, imageQuality})` | `Future<MagicFile?>` | One image from the gallery. `imageQuality` is 0 to 100. |
| `Pick.images({maxWidth, maxHeight, imageQuality})` | `Future<List<MagicFile>>` | Several images from the gallery. |
| `Pick.camera({preferredCamera, maxWidth, maxHeight, imageQuality, fallbackToGallery, onError})` | `Future<MagicFile?>` | A photo from the camera. |
| `Pick.useCapture({photo, video})` | `void` | Replaces `image_picker` behind `Pick.camera` and `Pick.recordVideo` with the app's own camera screen; one left out stays with `image_picker`. |
| `Pick.useCamera(capture)` | `void` | The same for `Pick.camera` alone, with a capture that answers an `XFile`; `null` restores `image_picker`. |
| `Pick.media({maxWidth, maxHeight, imageQuality})` | `Future<MagicFile?>` | One image or one video from the gallery. |
| `Pick.video({maxDuration})` | `Future<MagicFile?>` | One video from the gallery. |
| `Pick.recordVideo({preferredCamera, maxDuration, fallbackToGallery, onError})` | `Future<MagicFile?>` | A video recorded with the camera. |
| `Pick.lost({onError})` | `Future<List<MagicFile>>` | The photos and videos of a pick Android lost by closing the app; empty elsewhere. |
| `Pick.file({extensions})` | `Future<MagicFile?>` | One file of any type, or of the listed extensions. |
| `Pick.files({extensions})` | `Future<List<MagicFile>>` | Several files. |
| `Pick.directory({androidOptions})` | `Future<Uri?>` | A directory: the `content://` tree uri on Android, a `file` uri elsewhere. Not supported on the web. |
| `Pick.saveFile({fileName, bytes, mimeType, dialogTitle})` | `Future<Uri?>` | Writes `bytes` through the save dialog and answers where they went. |
| `Pick.shareText(text, {subject, origin})` | `Future<void>` | Shares a text or a link through the share sheet. |
| `Pick.fake([answer])`, `Pick.unfake()` | `FakeShareSheet`, `void` | Replaces the share sheet in a test, and puts it back. |

<a name="images"></a>
## Images

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> main() async {
  final image = await Pick.image(maxWidth: 800, maxHeight: 800);
  final gallery = await Pick.images(imageQuality: 80);

  print(image?.name);
  print(gallery.length); // 0 when the user cancels
}
```

`maxWidth` and `maxHeight` are pixel limits that shrink the picked image; leave them unset to keep the original. `imageQuality` is a number from 0 to 100.

<a name="camera"></a>
## Camera

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> main() async {
  final photo = await Pick.camera(
    preferredCamera: CameraDevice.front,
    fallbackToGallery: true,
    onError: (Object error) => print('Camera failed: $error'),
  );

  print(photo?.name);
}
```

`CameraDevice` is re-exported from this package, so no extra import is needed. When the camera fails, for example because the permission was refused, the outcome depends on two arguments:

| `onError` | `fallbackToGallery` | What happens on failure |
|:----------|:--------------------|:------------------------|
| unset | `false` | The error is rethrown. |
| set | `false` | `onError` runs and the call answers `null`. |
| either | `true` | `onError` runs when set, then the gallery picker opens. |

With `fallbackToGallery: true` the gallery also opens when the user closes the camera without a photo. `Pick.recordVideo` takes the same two arguments and falls back to `Pick.video`.

<a name="your-own-camera"></a>
## Your Own Camera

On iOS `Pick.camera` opens `UIImagePickerController`, whose interface Apple supports in portrait only. A photo taken with the iPhone held sideways is still a landscape image, but the camera screen does not rotate with a landscape app. An app that needs a landscape camera screen, or any camera screen of its own, registers it with `Pick.useCapture` and keeps calling `Pick.camera` and `Pick.recordVideo`.

A capture receives the arguments of the call: `PickCameraRequest` (`preferredCamera`, `maxWidth`, `maxHeight`, `imageQuality`) for a photo and `PickVideoRequest` (`preferredCamera`, `maxDuration`) for a video. It answers a `MagicFile`, or `null` for a cancel. `Pick` returns that file as it is, so the capture applies the limits itself. A throw is a camera failure: it goes to `onError` and `fallbackToGallery` exactly as above. `Pick.useCapture()` puts `image_picker` back for both.

### With magic_camera

[`magic_camera`](https://pub.dev/packages/magic_camera) has a ready camera screen that also lays itself out for landscape. `magic_picker` does not depend on it, because it brings the Android camera permission and libraries that an app with a gallery picker alone does not need. Add it with `flutter pub add magic_camera`, follow its installation page and call this from a service provider's `boot()`:

```dart
import 'dart:math' show min;

import 'package:magic/magic.dart';
import 'package:magic_camera/magic_camera.dart' hide CameraDevice;
import 'package:magic_picker/magic_picker.dart';

void useMagicCamera() {
  // Windows, Linux, tvOS, and a web page without HTTPS.
  if (!Camera.isSupported) return;

  Pick.useCapture(photo: _takePhoto, video: _recordVideo);
}

Future<MagicFile?> _takePhoto(PickCameraRequest request) async {
  await _askForCamera();
  final limits = [?request.maxWidth, ?request.maxHeight];

  return _open(
    CameraPage(
      lens: _lensOf(request.preferredCamera),
      maxSide: limits.isEmpty ? null : limits.reduce(min).round(),
      quality: (request.imageQuality ?? 90).clamp(1, 100),
    ),
  );
}

Future<MagicFile?> _recordVideo(PickVideoRequest request) async {
  await _askForCamera();
  final sound = await _mayRecordSound();

  return _open(
    CameraPage(
      lens: _lensOf(request.preferredCamera),
      video: true,
      audio: sound,
      maxDuration: request.maxDuration,
      shutterBuilder: CameraPage.removed, // A video only, no photo.
    ),
  );
}

/// The page shows a refusal itself; the throw brings it to the `onError` and
/// `fallbackToGallery` of the pick instead.
Future<void> _askForCamera() async {
  if (await Camera.permission(ask: true) == CameraPermission.denied) {
    throw const CameraException(CameraFailure.denied);
  }
}

/// A browser throws when there is no microphone or another app holds it. The
/// video is then silent instead of lost.
Future<bool> _mayRecordSound() async {
  try {
    final microphone = await Camera.permission(
      kind: CameraPermissionKind.microphone,
      ask: true,
    );

    return microphone == CameraPermission.granted;
  } on CameraException {
    return false;
  }
}

CameraLens _lensOf(CameraDevice device) =>
    device == CameraDevice.front ? CameraLens.front : CameraLens.back;

Future<MagicFile?> _open(CameraPage page) =>
    Camera.open(MagicRouter.instance.navigatorKey.currentContext!, page: page);
```

- Both packages export a `CameraDevice`. The one in a request is `magic_picker`'s, so hide the other.
- `maxSide` limits the longer side, so the photo fits inside both limits and can be smaller than the one `image_picker` makes of the same numbers.
- A camera that fails once the page is open, for example because another app holds it, shows its message there. Closing the page then counts as a cancel: `onError` does not run, and `fallbackToGallery` still opens the gallery.
- A video with sound needs the microphone entries of `magic_camera`'s installation page. For silent videos leave out `_mayRecordSound` and `audio`: iOS and macOS end an app that asks without its usage string.
- `magic_camera` adds the `CAMERA` permission to the Android manifest. From then on `image_picker` asks for it too, before it opens the system camera for a `Pick.camera` or `Pick.recordVideo` without a capture of the app's own.

### With an XFile

`Pick.useCamera` takes a photo capture that answers an `XFile`, which is what the `camera` package gives. It replaces the photo capture of `Pick.useCapture` and leaves the video one alone:

```dart
import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart';
import 'package:magic_picker/magic_picker.dart';

void registerCamera(Widget Function(PickCameraRequest request) cameraPage) {
  Pick.useCamera((PickCameraRequest request) {
    // The app's own page; it pops with the photo, or with nothing when the
    // user closes it.
    return MagicRouter.instance.navigatorKey.currentState!.push<XFile>(
      PageRouteBuilder<XFile>(pageBuilder: (context, _, _) => cameraPage(request)),
    );
  });
}
```

`Pick.useCamera(null)` goes back to `image_picker` for the photo. Whichever package takes the pictures, its permission entries and its orientation setup are the app's.

<a name="video"></a>
## Video

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> main() async {
  final clip = await Pick.video(maxDuration: const Duration(seconds: 30));
  final recording = await Pick.recordVideo(
    preferredCamera: CameraDevice.rear,
    maxDuration: const Duration(minutes: 1),
  );

  print(clip?.isVideo); // true
  print(recording?.name);
}
```

<a name="lost-photos-on-android"></a>
## Lost Photos on Android

Android may close an app while the camera or the gallery is in front of it. The user takes the photo, the app starts again, and the `Future` of the original pick never completes. `image_picker` keeps the result, and `Pick.lost` hands it out:

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> recoverPick() async {
  final recovered = await Pick.lost(
    onError: (Object error) => print('Lost pick failed: $error'),
  );

  for (final file in recovered) {
    await file.storeAs('recovered');
  }
}
```

Call it once when the app starts, after the first frame rather than in `main()`, and before the next pick. Android saves a camera photo or video only after its media scan, and nothing says when that ends: an empty answer can be too early. The plugin keeps the result until a call returns it or a new pick starts, so asking again later is safe. It hands the data out once, so a second call answers an empty list. The answer does not say what the file was picked for, so save that (the screen, the record being edited) before you open a picker.

It returns images and videos from `image`, `images`, `media`, `video`, `camera` and `recordVideo`. Files from `file` and `files` are not recovered, and neither is what a `Pick.useCapture` or `Pick.useCamera` capture built on another package took. On iOS, the web and desktop the answer is always empty and the plugin is not called.

Pass `onError`: a lost pick that had failed, a failed retrieval and a recovered file that cannot be read go to it, and the readable files are still returned. Without it the first failure is thrown, and the other files are lost with it. A pick that had failed does not always reach it: `image_picker_android` 0.8.13 drops such a result, and `Pick.lost` then answers an empty list.

<a name="files"></a>
## Files

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> main() async {
  final anyFile = await Pick.file();
  final pdf = await Pick.file(extensions: ['pdf']);
  final documents = await Pick.files(extensions: ['pdf', 'doc', 'docx']);
  final directory = await Pick.directory();

  print([anyFile?.name, pdf?.name, documents.length, directory]);
}
```

`extensions` are written without the dot. Passing the list restricts the dialog to those types; leaving it out allows any file. File contents are not read at pick time: bytes load on demand through `readAsBytes`, so a large selection costs nothing until you store or upload it.

<a name="saving-a-file"></a>
## Saving a File

```dart
import 'dart:typed_data';

import 'package:magic_picker/magic_picker.dart';

Future<void> save(Uint8List pdfBytes) async {
  final savedTo = await Pick.saveFile(
    fileName: 'report.pdf',
    bytes: pdfBytes,
  );

  if (savedTo != null && savedTo.scheme == 'file') {
    print(savedTo.toFilePath());
  }
}
```

`saveFile` opens the platform save dialog, writes the bytes and answers the `Uri` it wrote to, or `null` when the user cancels. The web has no dialog here: the browser downloads the file. The scheme depends on the platform:

| Platform | Scheme |
|:---------|:-------|
| Desktop and iOS | `file` |
| Android | None: the answer is the path part of the Storage Access Framework document uri, not a path you can open |
| Web | None: the answer is always `null`, because the browser reports no location |

Call `toFilePath()` only after checking for `file`. The MIME type comes from the extension of `fileName` (`report.pdf` becomes `application/pdf`) and falls back to `application/octet-stream`. Pass `mimeType` when the extension does not describe the content: Android and the browser both use it to choose the app that opens the file.

<a name="sharing-text"></a>
## Sharing Text

```dart
import 'dart:ui';

import 'package:magic_picker/magic_picker.dart';

Future<void> invite(Rect buttonRect) async {
  await Pick.shareText(
    'https://example.com/@me',
    subject: 'Find me here',
    origin: buttonRect,
  );
}
```

`shareText` hands a text, a link included, to `share_plus`. `origin` is the rect of the tapped control in global coordinates, sent as `sharePositionOrigin`. An iPad needs it to anchor the popover to that control (without it the popover points at the centre of the screen), and a Mac places the picker at it; other platforms ignore it. `subject` is the subject of an email or message built from the share, where the platform takes one. An empty `text` throws an `ArgumentError`, and an empty `subject` keeps the sheet from opening on iOS, so pass `null` for a blank one.

Read the rect from the render box of the widget that was tapped:

```dart
import 'package:flutter/widgets.dart';

Rect originOf(BuildContext context) {
  final box = context.findRenderObject()! as RenderBox;

  return box.localToGlobal(Offset.zero) & box.size;
}
```

Closing the sheet is not an error: the call completes. A completed call does not say that anything was sent. A platform failure throws where the platform reports one, so catch it where the app has something to tell the user. What each platform does:

| Platform | What opens | A closed sheet | A failure |
|:---------|:-----------|:---------------|:----------|
| Android | The system chooser | Completes | Throws a `PlatformException` |
| iOS | The activity sheet | Completes | Throws a `PlatformException` when the app has no window to show it in; an action that fails after it is chosen completes |
| macOS | The sharing picker | Completes | The picker reports none |
| Windows 10 1809 and later | The system share UI; the call completes as soon as it is asked for | Not reported | Not reported |
| Linux and older Windows | No sheet: a `mailto:` link with the text as the body | Not reported | Throws when the link cannot be opened |
| Web | The Web Share API, or a `mailto:` link where the browser cannot or will not share | Completes | Not reported |

<a name="working-with-the-result"></a>
## Working with the Result

`MagicFile` is core's class; these are the members used most after a pick.

| Member | Meaning |
|:-------|:--------|
| `name`, `extension`, `mimeType` | The file name, its extension without the dot, and a MIME type: the one the picker reports, else one derived from the name (`null` when the extension is unknown). |
| `size` | Bytes, filled for every pick. Treat `null` and `0` as unknown when you enforce an upload limit. |
| `path` | The file path when the platform gives one, `null` otherwise; mobile and desktop picks give one. On the web an image, video or media pick answers a `blob:` URL; a `Pick.file` or `Pick.files` pick answers `null`. |
| `isImage`, `isVideo` | Derived from the extension. |
| `readAsBytes()` | The bytes, read once and cached. |
| `store(path, {disk})`, `storeAs(directory, {disk})` | Write to `Storage`; `storeAs` generates a unique name. |
| `upload(url, {fieldName, data, headers})` | Send as multipart form data through `Http`. |

```dart
import 'package:magic_picker/magic_picker.dart';

Future<void> uploadAvatar() async {
  final image = await Pick.image(maxWidth: 512, imageQuality: 80);
  if (image == null) return;

  final response = await image.upload('/api/user/avatar', fieldName: 'avatar');
  print(response.successful);
}
```

<a name="platform-support"></a>
## Platform Support

| Method | Android | iOS | Web | Desktop |
|:-------|:--------|:----|:----|:--------|
| `image`, `images`, `media`, `video` | yes | yes | yes | yes |
| `camera`, `recordVideo` | yes | yes | yes | needs a capture ([your own camera](#your-own-camera)) or a custom `image_picker` camera delegate |
| `file`, `files`, `saveFile` | yes | yes | yes | yes |
| `lost` | yes | always empty | always empty | always empty |
| `directory` | yes | yes | no | yes |
| `shareText` | yes | yes | share or `mailto:` | share sheet on macOS and Windows 10 1809 and later, `mailto:` elsewhere |

Each platform's permission setup (photo library and camera usage descriptions on iOS and macOS, file-access entitlements on macOS) is the app's responsibility.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Treating `null` as a failure | `null` is a cancelled pick. Return early. Two calls differ: `Pick.saveFile` on the web always answers `null`, and off Android a `null` from `Pick.directory` can also be a failure (see below). |
| Calling `Pick.camera` with no `onError` and no fallback | A refused permission rethrows. Pass one of the two. |
| Expecting the `Pick.camera` screen to turn landscape on an iPhone | The `UIImagePickerController` interface stays portrait, whatever the app's orientations (the photo itself follows how the phone is held). Register a capture with a landscape screen through `Pick.useCapture`. |
| Importing `magic_camera` beside `magic_picker` and naming `CameraDevice` | Both export one, so the name is ambiguous. Import `magic_camera` with `hide CameraDevice`. |
| Reading `path` on the web | It is a `blob:` URL for an image pick and `null` for a `Pick.file` pick, and neither is a file path; use `readAsBytes` or `store`. |
| Trusting `size` as a limit | It can be `null` or `0` when the file vanished after the pick. Check the stored size too. |
| Calling `savedTo.toFilePath()` without checking the scheme | Only a `file` uri is a path you can open; the Android answer has no scheme, so it converts to a string that is not a real file path, and the web answers `null`. |
| Passing `withData` to `Pick.file` or `Pick.files` | The parameter no longer exists. Read bytes with `readAsBytes`. |
| Calling `Pick.directory` on the web | It is not supported there. |
| Calling `Pick.shareText` without `origin` in an app that runs on an iPad | The popover points at the centre of the screen. Pass the rect of the tapped control. |
| Reading a completed `Pick.shareText` as "the text was sent" | A closed sheet completes too, and the call returns no result. |
| Reading `Pick.directory()` as a path | On Android it answers the `content://` tree uri, which `dart:io` cannot open: read it with a Storage Access Framework package or your own platform channel. Call `toFilePath()` only on a `file` uri. |
| Comparing `toFilePath()` of a picked directory with a path saved by magic_picker 1.x | It ends in a separator (`/tmp/documents/`), which the 1.x string did not. Drop the trailing separator before you compare or split, except on a root (`/`, `C:\`), where it is part of the path. |
| Expecting every failed `Pick.directory` to throw | On Android a failed pick throws; on iOS, macOS, Windows and Linux a failure can answer `null`, and the call cannot tell it from a cancel. |
| Writing into the picked directory on Android, or reopening it after a restart | The default grant is transient and read only. Add `android_file_picker` to your `pubspec.yaml` and pass `androidOptions: FilePickerAndroidOptions(safOptions: AndroidSAFOptions(grant: AndroidSAFGrant.lifetime, accessMode: AndroidSAFAccessMode.readWrite))`. |

<a name="related-documentation"></a>
## Related Documentation

- [XFile Conversion](./xfile.md): handing a picked file to code that speaks `XFile`.
- [Download](./download.md): sharing a stored file with `Storage.download`.
- [Testing](../guides/testing.md): testing code that calls `Pick`.
