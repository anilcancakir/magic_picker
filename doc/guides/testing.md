# Testing

Test code that calls `Pick`, `Storage.download` and the `XFile` conversions without a device, a real share sheet or a mocking library.

- [The Download Handler](#the-download-handler)
- [Faking the Share Sheet](#faking-the-share-sheet)
- [Resetting the Static](#resetting-the-static)
- [Faking the Pickers](#faking-the-pickers)
- [Converting Files](#converting-files)
- [Related Documentation](#related-documentation)

<a name="the-download-handler"></a>
## The Download Handler

`PickerServiceProvider` takes a `share` callback in place of the platform share sheet, which a test cannot reach without a platform channel. Boot the provider by hand and record what it is asked to share:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart';
import 'package:magic_picker/magic_picker.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  late List<ShareParams> shared;

  setUp(() {
    MagicApp.reset();
    Magic.flush();
    shared = <ShareParams>[];
  });

  tearDown(() {
    LocalAdapterContract.downloadHandler = null;
  });

  test('boot installs the download handler', () async {
    expect(LocalAdapterContract.downloadHandler, isNull);

    await PickerServiceProvider(
      Magic.app,
      share: (ShareParams params) async => shared.add(params),
    ).boot();

    await LocalAdapterContract.downloadHandler!('/tmp/a.txt', 'report.txt');

    expect(shared.single.fileNameOverrides, <String>['report.txt']);
  });
}
```

`share_plus` is a dependency of this package, so add it to your own `dev_dependencies` when a test names `ShareParams`. To go through `Storage.download`, boot Magic with the provider in `'app': {'providers': [...]}`; `Magic.init` reads `path_provider`, so mock its channel in `setUpAll`.

<a name="faking-the-share-sheet"></a>
## Faking the Share Sheet

`Pick.fake()` replaces the share sheet behind `Pick.shareText` and returns a `FakeShareSheet` that records what was handed to it, so the test needs no platform channel and no `share_plus` dependency:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart';
import 'package:magic_picker/magic_picker.dart';

void main() {
  setUp(() {
    MagicApp.reset();
    Magic.flush();
  });

  test('the invite button shares the profile link', () async {
    final sheet = Pick.fake();

    await Pick.shareText('https://example.com/@me');

    sheet.assertSharedText((text) => text.contains('example.com/@me'));
    expect(sheet.shared.single.sharePositionOrigin, isNull);
  });
}
```

`assertSharedText` takes a predicate over the text and, when none matches, throws an `AssertionError` that lists what was shared. `shared` holds the `ShareParams` of every share in order. `Pick.fake` takes an optional answer that runs for each share: throw from it to test what the app does when the sheet fails.

```dart
import 'package:flutter/services.dart';
import 'package:magic_picker/magic_picker.dart';

void failTheSheet() {
  Pick.fake((params) async => throw PlatformException(code: 'Share failed'));
}
```

The fake is bound in the Magic container, so `Magic.flush()` removes it and so does `Pick.unfake()`. It takes the place of `share_plus`, so an empty text, which `share_plus` rejects, is recorded instead. It fakes `shareText` only: the pickers and `Storage.download` are not touched.

<a name="resetting-the-static"></a>
## Resetting the Static

`LocalAdapterContract.downloadHandler` is a static field. `MagicApp.reset()` and `Magic.flush()` do not clear it, so a handler installed by one test is still there in the next. Set it back to `null` in `tearDown`, as the sample above does. The captures registered with `Pick.useCapture` and `Pick.useCamera` are static too: a test that boots a provider which registers one calls `Pick.useCapture()` in `tearDown`, which clears both.

<a name="faking-the-pickers"></a>
## Faking the Pickers

`Pick` calls the platform singletons that `image_picker` and `file_picker` publish: `ImagePickerPlatform.instance` for images, camera and video, and `FilePickerPlatform.instance` for files, directories and the save dialog. A test replaces the instance with a fake that extends the platform interface and restores the original afterwards. Depend on `image_picker_platform_interface` and `file_picker` in `dev_dependencies` to name them. The package's own `test/facades/pick_test.dart` shows complete fakes of both. The camera needs no platform fake: `Pick.useCapture(photo: (PickCameraRequest request) async => photo)` makes `Pick.camera` answer a `MagicFile` of the test, and `video:` does the same for `Pick.recordVideo`.

<a name="converting-files"></a>
## Converting Files

The conversions need no fake. Build a `MagicFile` by hand and convert it:

```dart
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart';
import 'package:magic_picker/magic_picker.dart';

void main() {
  setUp(() {
    MagicApp.reset();
    Magic.flush();
  });

  test('a MagicFile with a path wraps into an XFile', () {
    final file = MagicFile(
      path: '/tmp/photo.jpg',
      name: 'photo.jpg',
      mimeType: 'image/jpeg',
    );

    final XFile xFile = file.toXFile();

    expect(xFile.path, '/tmp/photo.jpg');
  });
}
```

This test runs on the VM, where `toXFile` is synchronous. It would not compile for the web, where the method returns a `Future`; run web tests with `flutter test --platform chrome` and `await` the result.

<a name="related-documentation"></a>
## Related Documentation

- [Pick](../basics/pick.md): the facade under test.
- [XFile Conversion](../basics/xfile.md): the two extensions and their platform split.
- [Download](../basics/download.md): the handler `PickerServiceProvider` installs.
