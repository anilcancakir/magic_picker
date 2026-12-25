import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:magic/magic.dart' show Magic, MagicApp, MagicFile;
import 'package:magic_picker/magic_picker.dart';

/// A [PlatformFile] whose members are supplied by the test.
///
/// `file_picker` 12 turned [PlatformFile] into an abstract base class whose
/// content is read lazily, so a fake has to answer the read methods rather
/// than expose byte and length fields.
final class FakePlatformFile extends PlatformFile {
  @override
  final String name;

  @override
  final Uri uri;

  /// The length the platform reported at pick time, or null when it reported
  /// none. Mirrors [PlatformFile.lengthSync]'s nullable contract.
  final int? reportedLength;

  /// The bytes [readAsBytes] resolves with.
  final Uint8List content;

  FakePlatformFile({
    required this.name,
    required this.uri,
    required this.content,
    this.reportedLength,
  });

  @override
  XFile get xFile => XFile(uri.toString());

  @override
  int? lengthSync() => reportedLength;

  /// Mirrors every shipped platform file: hand back the size the picker
  /// reported, and fall back to measuring the file when it reported none.
  @override
  Future<int> length() async => reportedLength ?? content.length;

  @override
  Future<Uint8List> readAsBytes() async => content;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(content);
}

/// A [FilePickerPlatform] that answers with whatever the test staged, and
/// records the arguments the [Pick] facade forwarded.
class FakeFilePickerPlatform extends FilePickerPlatform {
  PlatformFile? singleFile;
  List<PlatformFile> multipleFiles = const [];
  Uri? directoryUri;

  /// What the last `pickDirectory` call received for Android.
  AndroidOptions? lastDirectoryAndroidOptions;
  Uri? savedUri;

  bool pickFileCalled = false;
  bool pickFilesCalled = false;

  FileType? lastType;
  List<String>? lastAllowedExtensions;
  String? lastSaveFileName;
  Uint8List? lastSaveBytes;
  String? lastSaveMimeType;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    pickFileCalled = true;
    lastType = type;
    lastAllowedExtensions = allowedExtensions;

    return singleFile;
  }

  @override
  Future<List<PlatformFile>> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    pickFilesCalled = true;
    lastType = type;
    lastAllowedExtensions = allowedExtensions;

    return multipleFiles;
  }

  @override
  Future<Uri?> pickDirectory({
    String? dialogTitle,
    String? initialDirectory,
    AndroidOptions androidOptions = const AndroidOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastDirectoryAndroidOptions = androidOptions;

    return directoryUri;
  }

  @override
  Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    lastSaveFileName = fileName;
    lastSaveBytes = bytes;
    lastSaveMimeType = mimeType;

    return savedUri;
  }
}

void main() {
  late FakeFilePickerPlatform platform;

  setUp(() {
    MagicApp.reset();
    Magic.flush();

    platform = FakeFilePickerPlatform();
    FilePickerPlatform.instance = platform;
  });

  group('Pick.file', () {
    test('returns null when the user cancels', () async {
      platform.singleFile = null;

      expect(await Pick.file(), isNull);
    });

    test('picks through the single-file API, not the multi-file one', () async {
      platform.singleFile = FakePlatformFile(
        name: 'report.pdf',
        uri: Uri.file('/tmp/report.pdf'),
        content: Uint8List.fromList([1, 2, 3]),
      );

      await Pick.file();

      expect(platform.pickFileCalled, isTrue);
      expect(platform.pickFilesCalled, isFalse);
    });

    test('maps the picked file onto MagicFile', () async {
      platform.singleFile = FakePlatformFile(
        name: 'report.pdf',
        uri: Uri.file('/tmp/report.pdf'),
        content: Uint8List.fromList([1, 2, 3]),
        reportedLength: 3,
      );

      final file = await Pick.file();

      expect(file!.name, 'report.pdf');
      expect(file.path, '/tmp/report.pdf');
      expect(file.size, 3);
      expect(file.mimeType, 'application/pdf');
      expect(file.extension, 'pdf');
    });

    test('reads bytes lazily through the platform file', () async {
      platform.singleFile = FakePlatformFile(
        name: 'note.txt',
        uri: Uri.file('/tmp/note.txt'),
        content: Uint8List.fromList([7, 8, 9]),
      );

      final file = await Pick.file();

      expect(await file!.readAsBytes(), [7, 8, 9]);
    });

    test('measures the file when the picker reports no size', () async {
      // The Windows and Linux pickers return a path and no size, so
      // lengthSync() is null there and only length() answers.
      platform.singleFile = FakePlatformFile(
        name: 'export.bin',
        uri: Uri.file('/tmp/export.bin'),
        content: Uint8List.fromList([1, 2, 3, 4]),
      );

      final file = await Pick.file();

      expect(file!.size, 4);
    });

    test('leaves path null for a non-file uri', () async {
      platform.singleFile = FakePlatformFile(
        name: 'blob.png',
        uri: Uri.parse('blob:https://example.com/abc'),
        content: Uint8List.fromList([1]),
      );

      final file = await Pick.file();

      expect(file!.path, isNull);
    });

    test('filters by custom extensions when given', () async {
      await Pick.file(extensions: ['pdf', 'doc']);

      expect(platform.lastType, FileType.custom);
      expect(platform.lastAllowedExtensions, ['pdf', 'doc']);
    });

    test('picks any type when no extension is given', () async {
      await Pick.file();

      expect(platform.lastType, FileType.any);
      expect(platform.lastAllowedExtensions, isNull);
    });
  });

  group('Pick.files', () {
    test('returns an empty list when the user cancels', () async {
      platform.multipleFiles = const [];

      expect(await Pick.files(), isEmpty);
    });

    test('maps every picked file', () async {
      platform.multipleFiles = [
        FakePlatformFile(
          name: 'a.png',
          uri: Uri.file('/tmp/a.png'),
          content: Uint8List.fromList([1]),
        ),
        FakePlatformFile(
          name: 'b.jpg',
          uri: Uri.file('/tmp/b.jpg'),
          content: Uint8List.fromList([2]),
        ),
      ];

      final files = await Pick.files();

      expect(files.map((file) => file.name), ['a.png', 'b.jpg']);
      expect(files.map((file) => file.mimeType), ['image/png', 'image/jpeg']);
    });

    test('picks through the multi-file API', () async {
      await Pick.files();

      expect(platform.pickFilesCalled, isTrue);
      expect(platform.pickFileCalled, isFalse);
    });
  });

  group('Pick.directory', () {
    test('returns the selected directory as a file uri', () async {
      platform.directoryUri = Uri.directory('/tmp/documents');

      expect(await Pick.directory(), Uri.directory('/tmp/documents'));
    });

    test('returns the content tree uri the platform grants', () async {
      final tree = Uri.parse(
        'content://com.android.externalstorage.documents/tree/primary%3ADocs',
      );
      platform.directoryUri = tree;

      expect(await Pick.directory(), tree);
    });

    test('returns null when the user cancels', () async {
      platform.directoryUri = null;

      expect(await Pick.directory(), isNull);
    });

    test('forwards the Android options, so an app can ask for a lasting '
        'grant', () async {
      const options = _RecordedAndroidOptions();

      await Pick.directory(androidOptions: options);

      expect(platform.lastDirectoryAndroidOptions, same(options));
    });
  });

  group('Pick.saveFile', () {
    test('returns the uri the platform saved to', () async {
      platform.savedUri = Uri.file('/tmp/report.pdf');

      final uri = await Pick.saveFile(
        fileName: 'report.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      );

      expect(uri, Uri.file('/tmp/report.pdf'));
    });

    test('returns null when the user cancels', () async {
      platform.savedUri = null;

      final uri = await Pick.saveFile(
        fileName: 'report.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      );

      expect(uri, isNull);
    });

    test('derives the mime type from the file name', () async {
      await Pick.saveFile(
        fileName: 'report.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      );

      expect(platform.lastSaveMimeType, 'application/pdf');
    });

    test('falls back to a binary mime type for an unknown extension', () async {
      await Pick.saveFile(
        fileName: 'archive.xyz',
        bytes: Uint8List.fromList([1]),
      );

      expect(platform.lastSaveMimeType, 'application/octet-stream');
    });

    test(
      'falls back to a binary mime type when the name has no extension',
      () async {
        await Pick.saveFile(fileName: 'report', bytes: Uint8List.fromList([1]));

        expect(platform.lastSaveMimeType, 'application/octet-stream');
      },
    );

    test('forwards an explicit mime type unchanged', () async {
      await Pick.saveFile(
        fileName: 'report.bin',
        bytes: Uint8List.fromList([1]),
        mimeType: 'application/pdf',
      );

      expect(platform.lastSaveMimeType, 'application/pdf');
    });
  });

  group('Pick.image', () {
    late ImagePickerPlatform original;

    setUp(() => original = ImagePickerPlatform.instance);
    tearDown(() => ImagePickerPlatform.instance = original);

    test('carries the picked file size', () async {
      // An image pick never set MagicFile.size, so a caller's upload limit
      // had nothing to read and let every oversize image through.
      ImagePickerPlatform.instance = _FakeImagePicker(
        XFile.fromData(
          Uint8List(600 * 1024),
          name: 'logo.png',
          mimeType: 'image/png',
        ),
      );

      final MagicFile? file = await Pick.image();

      expect(file?.size, 600 * 1024);
    });

    test('carries the size of every image in a multi pick', () async {
      ImagePickerPlatform.instance = _FakeImagePicker(
        XFile.fromData(Uint8List(3), name: 'a.png'),
      );

      final List<MagicFile> files = await Pick.images();

      expect(files.map((MagicFile f) => f.size), [3]);
    });

    test(
      'a camera, media, video and recorded video pick carry the size',
      () async {
        // Every image_picker path shares the one conversion, and each read a
        // null size before it carried one.
        ImagePickerPlatform.instance = _FakeImagePicker(
          XFile.fromData(Uint8List(42), name: 'clip.mp4'),
        );

        expect((await Pick.camera())?.size, 42);
        expect((await Pick.media())?.size, 42);
        expect((await Pick.video())?.size, 42);
        expect((await Pick.recordVideo())?.size, 42);
      },
    );
  });

  group('Pick source routing', () {
    late ImagePickerPlatform original;
    late _FakeImagePicker picker;

    setUp(() {
      original = ImagePickerPlatform.instance;
      picker = _FakeImagePicker(XFile.fromData(Uint8List(1), name: 'a.png'));
      ImagePickerPlatform.instance = picker;
    });
    tearDown(() => ImagePickerPlatform.instance = original);

    test('image and video pick from the gallery', () async {
      await Pick.image();
      await Pick.video();

      expect(picker.sources, [ImageSource.gallery, ImageSource.gallery]);
    });

    test('camera and recordVideo pick from the camera', () async {
      await Pick.camera();
      await Pick.recordVideo();

      expect(picker.sources, [ImageSource.camera, ImageSource.camera]);
    });
  });

  group('Pick.camera failure handling', () {
    late ImagePickerPlatform original;
    late List<Object> reported;

    final XFile photo = XFile.fromData(Uint8List(1), name: 'a.png');
    final StateError denied = StateError('camera denied');

    setUp(() {
      original = ImagePickerPlatform.instance;
      reported = <Object>[];
    });
    tearDown(() => ImagePickerPlatform.instance = original);

    _FakeImagePicker install(_FakeImagePicker picker) {
      ImagePickerPlatform.instance = picker;

      return picker;
    }

    test('rethrows without onError and without a fallback', () async {
      final picker = install(
        _FakeImagePicker(photo, errors: {ImageSource.camera: denied}),
      );

      await expectLater(Pick.camera(), throwsA(same(denied)));
      expect(picker.sources, [ImageSource.camera]);
    });

    test('reports to onError and answers null without a fallback', () async {
      final picker = install(
        _FakeImagePicker(photo, errors: {ImageSource.camera: denied}),
      );

      final MagicFile? file = await Pick.camera(onError: reported.add);

      expect(file, isNull);
      expect(reported, [same(denied)]);
      expect(picker.sources, [ImageSource.camera]);
    });

    test('opens the gallery with a fallback and no onError', () async {
      final picker = install(
        _FakeImagePicker(photo, errors: {ImageSource.camera: denied}),
      );

      final MagicFile? file = await Pick.camera(fallbackToGallery: true);

      expect(file?.size, 1);
      expect(picker.sources, [ImageSource.camera, ImageSource.gallery]);
    });

    test('reports to onError, then opens the gallery', () async {
      final picker = install(
        _FakeImagePicker(photo, errors: {ImageSource.camera: denied}),
      );

      final MagicFile? file = await Pick.camera(
        fallbackToGallery: true,
        onError: reported.add,
      );

      expect(file?.size, 1);
      expect(reported, [same(denied)]);
      expect(picker.sources, [ImageSource.camera, ImageSource.gallery]);
    });

    test('opens the gallery when the camera is closed with no photo', () async {
      final picker = install(
        _FakeImagePicker(photo, cancelled: {ImageSource.camera}),
      );

      final MagicFile? file = await Pick.camera(fallbackToGallery: true);

      expect(file?.size, 1);
      expect(picker.sources, [ImageSource.camera, ImageSource.gallery]);
    });

    test(
      'answers null without opening the gallery when not asked to',
      () async {
        final picker = install(
          _FakeImagePicker(photo, cancelled: {ImageSource.camera}),
        );

        expect(await Pick.camera(), isNull);
        expect(picker.sources, [ImageSource.camera]);
      },
    );

    test(
      'a gallery failure after a closed camera still reaches onError',
      () async {
        // The fallback is awaited inside the try block; returned bare, its
        // failure would escape the catch and onError would never fire.
        final StateError galleryDenied = StateError('gallery denied');
        install(
          _FakeImagePicker(
            photo,
            cancelled: {ImageSource.camera},
            errors: {ImageSource.gallery: galleryDenied},
          ),
        );

        // The catch retries the gallery, which fails again, so the call still
        // throws; what the `await` decides is whether onError ran first.
        await expectLater(
          Pick.camera(fallbackToGallery: true, onError: reported.add),
          throwsA(same(galleryDenied)),
        );
        expect(reported.first, same(galleryDenied));
      },
    );
  });

  group('Pick.useCamera', () {
    late ImagePickerPlatform original;
    late _FakeImagePicker picker;
    late List<Object> reported;

    final XFile hostPhoto = XFile.fromData(Uint8List(7), name: 'host.jpg');

    setUp(() {
      original = ImagePickerPlatform.instance;
      picker = _FakeImagePicker(XFile.fromData(Uint8List(1), name: 'a.png'));
      ImagePickerPlatform.instance = picker;
      reported = <Object>[];
    });
    tearDown(() {
      Pick.useCamera(null);
      ImagePickerPlatform.instance = original;
    });

    test(
      'a host capture answers Pick.camera instead of image_picker',
      () async {
        Pick.useCamera((PickCameraRequest request) async => hostPhoto);

        final MagicFile? file = await Pick.camera();

        expect(file?.size, 7);
        expect(picker.sources, isEmpty);
      },
    );

    test('the request carries every argument of Pick.camera', () async {
      PickCameraRequest? seen;
      Pick.useCamera((PickCameraRequest request) async {
        seen = request;

        return hostPhoto;
      });

      await Pick.camera(
        preferredCamera: CameraDevice.front,
        maxWidth: 800,
        maxHeight: 600,
        imageQuality: 70,
      );

      expect(seen?.preferredCamera, CameraDevice.front);
      expect(seen?.maxWidth, 800);
      expect(seen?.maxHeight, 600);
      expect(seen?.imageQuality, 70);
    });

    test(
      'a null answer is a cancel, and opens the gallery when asked',
      () async {
        Pick.useCamera((PickCameraRequest request) async => null);

        expect(await Pick.camera(), isNull);
        expect(picker.sources, isEmpty);

        final MagicFile? file = await Pick.camera(fallbackToGallery: true);

        expect(file?.size, 1);
        expect(picker.sources, [ImageSource.gallery]);
      },
    );

    test('a host failure takes the onError and fallback path', () async {
      final StateError denied = StateError('host camera denied');
      Pick.useCamera((PickCameraRequest request) async => throw denied);

      await expectLater(Pick.camera(), throwsA(same(denied)));

      final MagicFile? file = await Pick.camera(
        fallbackToGallery: true,
        onError: reported.add,
      );

      expect(reported, [same(denied)]);
      expect(file?.size, 1);
      expect(picker.sources, [ImageSource.gallery]);
    });

    test('null puts image_picker back', () async {
      Pick.useCamera((PickCameraRequest request) async => hostPhoto);
      Pick.useCamera(null);

      expect((await Pick.camera())?.size, 1);
      expect(picker.sources, [ImageSource.camera]);
    });

    test('a recorded video still goes through image_picker', () async {
      Pick.useCamera((PickCameraRequest request) async => hostPhoto);

      expect((await Pick.recordVideo())?.size, 1);
      expect(picker.sources, [ImageSource.camera]);
    });
  });

  group('Pick.useCapture', () {
    late ImagePickerPlatform original;
    late _FakeImagePicker picker;
    late List<Object> reported;

    final MagicFile hostPhoto = MagicFile(name: 'host.jpg', size: 7);
    final MagicFile hostClip = MagicFile(name: 'host.mp4', size: 9);

    setUp(() {
      original = ImagePickerPlatform.instance;
      picker = _FakeImagePicker(XFile.fromData(Uint8List(1), name: 'a.png'));
      ImagePickerPlatform.instance = picker;
      reported = <Object>[];
    });
    tearDown(() {
      Pick.useCapture();
      ImagePickerPlatform.instance = original;
    });

    test('the captured files are answered as they are', () async {
      Pick.useCapture(
        photo: (PickCameraRequest request) async => hostPhoto,
        video: (PickVideoRequest request) async => hostClip,
      );

      expect(await Pick.camera(), same(hostPhoto));
      expect(await Pick.recordVideo(), same(hostClip));
      expect(picker.sources, isEmpty);
    });

    test('the requests carry every argument of the call', () async {
      PickCameraRequest? photo;
      PickVideoRequest? video;
      Pick.useCapture(
        photo: (PickCameraRequest request) async {
          photo = request;

          return hostPhoto;
        },
        video: (PickVideoRequest request) async {
          video = request;

          return hostClip;
        },
      );

      await Pick.camera(
        preferredCamera: CameraDevice.front,
        maxWidth: 800,
        maxHeight: 600,
        imageQuality: 70,
      );
      await Pick.recordVideo(
        preferredCamera: CameraDevice.front,
        maxDuration: const Duration(seconds: 30),
      );

      expect(photo?.preferredCamera, CameraDevice.front);
      expect(photo?.maxWidth, 800);
      expect(photo?.maxHeight, 600);
      expect(photo?.imageQuality, 70);
      expect(video?.preferredCamera, CameraDevice.front);
      expect(video?.maxDuration, const Duration(seconds: 30));
    });

    test('a capture left out stays with image_picker', () async {
      Pick.useCapture(photo: (PickCameraRequest request) async => hostPhoto);

      expect((await Pick.recordVideo())?.size, 1);

      Pick.useCapture(video: (PickVideoRequest request) async => hostClip);

      expect((await Pick.camera())?.size, 1);
      expect(picker.sources, [ImageSource.camera, ImageSource.camera]);
    });

    test(
      'a null video is a cancel, and opens the gallery when asked',
      () async {
        Pick.useCapture(video: (PickVideoRequest request) async => null);

        expect(await Pick.recordVideo(), isNull);
        expect(picker.sources, isEmpty);

        final MagicFile? file = await Pick.recordVideo(fallbackToGallery: true);

        expect(file?.size, 1);
        expect(picker.sources, [ImageSource.gallery]);
      },
    );

    test('a failed video takes the onError and fallback path', () async {
      final StateError denied = StateError('host camera denied');
      Pick.useCapture(video: (PickVideoRequest request) async => throw denied);

      await expectLater(Pick.recordVideo(), throwsA(same(denied)));

      final MagicFile? file = await Pick.recordVideo(
        fallbackToGallery: true,
        onError: reported.add,
      );

      expect(reported, [same(denied)]);
      expect(file?.size, 1);
      expect(picker.sources, [ImageSource.gallery]);
    });

    test('the photo is the one of the last registration', () async {
      final XFile cameraPhoto = XFile.fromData(Uint8List(3), name: 'x.jpg');
      Pick.useCapture(
        photo: (PickCameraRequest request) async => hostPhoto,
        video: (PickVideoRequest request) async => hostClip,
      );

      Pick.useCamera((PickCameraRequest request) async => cameraPhoto);

      expect((await Pick.camera())?.size, 3);

      Pick.useCamera(null);

      expect((await Pick.camera())?.size, 1);
      // useCamera is about the photo only.
      expect(await Pick.recordVideo(), same(hostClip));
    });
  });

  group('Pick.recordVideo failure handling', () {
    late ImagePickerPlatform original;
    late List<Object> reported;

    final XFile clip = XFile.fromData(Uint8List(1), name: 'clip.mp4');
    final StateError denied = StateError('camera denied');

    setUp(() {
      original = ImagePickerPlatform.instance;
      reported = <Object>[];
    });
    tearDown(() => ImagePickerPlatform.instance = original);

    _FakeImagePicker install(_FakeImagePicker picker) {
      ImagePickerPlatform.instance = picker;

      return picker;
    }

    test('rethrows without onError and without a fallback', () async {
      install(_FakeImagePicker(clip, errors: {ImageSource.camera: denied}));

      await expectLater(Pick.recordVideo(), throwsA(same(denied)));
    });

    test('reports to onError and answers null without a fallback', () async {
      install(_FakeImagePicker(clip, errors: {ImageSource.camera: denied}));

      final MagicFile? file = await Pick.recordVideo(onError: reported.add);

      expect(file, isNull);
      expect(reported, [same(denied)]);
    });

    test('reports to onError, then opens the gallery', () async {
      final picker = install(
        _FakeImagePicker(clip, errors: {ImageSource.camera: denied}),
      );

      final MagicFile? file = await Pick.recordVideo(
        fallbackToGallery: true,
        onError: reported.add,
      );

      expect(file?.size, 1);
      expect(reported, [same(denied)]);
      expect(picker.sources, [ImageSource.camera, ImageSource.gallery]);
    });

    test(
      'a gallery failure after a closed camera still reaches onError',
      () async {
        final StateError galleryDenied = StateError('gallery denied');
        install(
          _FakeImagePicker(
            clip,
            cancelled: {ImageSource.camera},
            errors: {ImageSource.gallery: galleryDenied},
          ),
        );

        await expectLater(
          Pick.recordVideo(fallbackToGallery: true, onError: reported.add),
          throwsA(same(galleryDenied)),
        );
        expect(reported.first, same(galleryDenied));
      },
    );
  });

  group('Pick.lost', () {
    late ImagePickerPlatform original;
    late List<Object> reported;

    final PlatformException denied = PlatformException(code: 'denied');

    setUp(() {
      original = ImagePickerPlatform.instance;
      reported = <Object>[];
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
    });
    tearDown(() {
      debugDefaultTargetPlatformOverride = null;
      ImagePickerPlatform.instance = original;
    });

    _LostDataImagePicker install(LostDataResponse response) {
      final picker = _LostDataImagePicker(response);
      ImagePickerPlatform.instance = picker;

      return picker;
    }

    test('recovers one lost image from the single file', () async {
      install(
        LostDataResponse(
          file: XFile.fromData(Uint8List(3), path: '/tmp/photo.jpg'),
          type: RetrieveType.image,
        ),
      );

      final List<MagicFile> files = await Pick.lost();

      expect(files.map((MagicFile f) => f.name), ['photo.jpg']);
      expect(files.single.mimeType, 'image/jpeg');
      expect(files.single.size, 3);
    });

    test('recovers every file of a lost multi pick', () async {
      final XFile first = XFile.fromData(Uint8List(1), path: '/tmp/a.png');
      final XFile second = XFile.fromData(Uint8List(2), path: '/tmp/b.png');
      install(
        LostDataResponse(
          file: second,
          files: [first, second],
          type: RetrieveType.image,
        ),
      );

      final List<MagicFile> files = await Pick.lost();

      expect(files.map((MagicFile f) => f.name), ['a.png', 'b.png']);
    });

    test('recovers a lost video', () async {
      final XFile clip = XFile.fromData(Uint8List(4), path: '/tmp/clip.mp4');
      install(
        LostDataResponse(file: clip, files: [clip], type: RetrieveType.video),
      );

      final List<MagicFile> files = await Pick.lost();

      expect(files.single.isVideo, isTrue);
      expect(files.single.size, 4);
    });

    test('answers an empty list when nothing was lost', () async {
      final picker = install(LostDataResponse.empty());

      expect(await Pick.lost(), isEmpty);
      expect(picker.calls, 1);
    });

    test('throws the response exception without onError', () async {
      install(LostDataResponse(exception: denied, files: const []));

      await expectLater(Pick.lost(), throwsA(same(denied)));
    });

    test('hands the response exception to onError', () async {
      install(LostDataResponse(exception: denied, files: const []));

      final List<MagicFile> files = await Pick.lost(onError: reported.add);

      expect(files, isEmpty);
      expect(reported, [same(denied)]);
    });

    test('hands a failed retrieval to onError', () async {
      final StateError broken = StateError('channel broken');
      ImagePickerPlatform.instance = _LostDataImagePicker(
        LostDataResponse.empty(),
        error: broken,
      );

      expect(await Pick.lost(onError: reported.add), isEmpty);
      expect(reported, [same(broken)]);
    });

    group('with one unreadable file among the recovered', () {
      final XFile gone = XFile('/nowhere/gone.png');
      final XFile kept = XFile.fromData(Uint8List(2), path: '/tmp/kept.png');

      setUp(() {
        install(
          LostDataResponse(
            file: kept,
            files: [gone, kept],
            type: RetrieveType.image,
          ),
        );
      });

      test('keeps the others and hands the failure to onError', () async {
        final List<MagicFile> files = await Pick.lost(onError: reported.add);

        expect(files.map((MagicFile f) => f.name), ['kept.png']);
        expect(reported, [isA<FileSystemException>()]);
      });

      test('lets an error thrown by onError out, once', () async {
        final StateError own = StateError('the handler failed');
        int calls = 0;

        await expectLater(
          Pick.lost(
            onError: (_) {
              calls++;
              throw own;
            },
          ),
          throwsA(same(own)),
        );
        expect(calls, 1);
      });

      test('throws without onError', () async {
        await expectLater(Pick.lost(), throwsA(isA<FileSystemException>()));
      });
    });

    test('answers empty on iOS without calling the plugin', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      final picker = install(LostDataResponse(exception: denied));

      expect(await Pick.lost(), isEmpty);
      expect(picker.calls, 0);
    });
  });
}

/// Answers the lost data retrieval with [response], or throws [error], and
/// counts the calls.
class _LostDataImagePicker extends ImagePickerPlatform {
  _LostDataImagePicker(this.response, {this.error});

  final LostDataResponse response;
  final Object? error;
  int calls = 0;

  @override
  Future<LostDataResponse> getLostData() async {
    calls++;

    final Object? failure = error;
    if (failure != null) throw failure;

    return response;
  }
}

/// Answers every image and video pick with [file], and records the
/// [ImageSource] each one asked for in [sources].
///
/// A source listed in [errors] throws that error instead, and one listed in
/// [cancelled] answers `null` as a user who closes the picker does.
///
/// Extending the platform class passes its verification token, so no mock
/// mixin is needed to install it as [ImagePickerPlatform.instance].
class _FakeImagePicker extends ImagePickerPlatform {
  _FakeImagePicker(
    this.file, {
    this.errors = const <ImageSource, Object>{},
    this.cancelled = const <ImageSource>{},
  });

  final XFile file;
  final Map<ImageSource, Object> errors;
  final Set<ImageSource> cancelled;
  final List<ImageSource> sources = <ImageSource>[];

  XFile? _answer(ImageSource source) {
    sources.add(source);

    final Object? error = errors[source];
    if (error != null) throw error;

    return cancelled.contains(source) ? null : file;
  }

  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async => _answer(source);

  @override
  Future<List<XFile>> getMultiImageWithOptions({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async => [file];

  @override
  Future<List<XFile>> getMedia({required MediaOptions options}) async => [file];

  @override
  Future<XFile?> getVideo({
    required ImageSource source,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    Duration? maxDuration,
  }) async => _answer(source);
}

/// Stands in for `FilePickerAndroidOptions`, which lives in the Android
/// implementation package; the facade forwards any [AndroidOptions] as is.
class _RecordedAndroidOptions extends AndroidOptions {
  const _RecordedAndroidOptions();
}
