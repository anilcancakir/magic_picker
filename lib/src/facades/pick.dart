import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:magic/magic.dart' show Magic, MagicFile;
import 'package:share_plus/share_plus.dart' show ShareParams;

import '../storage/magic_file_xfile.dart';
import '../storage/mime_types.dart';
import '../share_sheet.dart';
import 'fake_share_sheet.dart';

/// What [Pick.camera] asks a capture registered with [Pick.useCapture] or
/// [Pick.useCamera] for: the arguments of the call. [Pick.camera] returns the
/// captured file as it is, so the capture applies the size and quality limits
/// itself.
class PickCameraRequest {
  /// The camera the caller prefers; a capture screen opens on it.
  final CameraDevice preferredCamera;

  /// Largest width of the photo in pixels, `null` for no limit.
  final double? maxWidth;

  /// Largest height of the photo in pixels, `null` for no limit.
  final double? maxHeight;

  /// JPEG quality from 0 to 100, `null` for the original quality.
  final int? imageQuality;

  const PickCameraRequest({
    required this.preferredCamera,
    this.maxWidth,
    this.maxHeight,
    this.imageQuality,
  });
}

/// What [Pick.recordVideo] asks a capture registered with [Pick.useCapture]
/// for: the arguments of the call. The capture ends the recording at
/// [maxDuration] itself.
class PickVideoRequest {
  /// The camera the caller prefers; a capture screen opens on it.
  final CameraDevice preferredCamera;

  /// The longest recording, `null` for no limit.
  final Duration? maxDuration;

  const PickVideoRequest({required this.preferredCamera, this.maxDuration});
}

/// A photo capture for [Pick.useCamera], for a camera package that answers an
/// `XFile`.
///
/// Answers the photo, or `null` when the user closed the camera without one.
/// A throw is a camera failure (a refused permission, no camera), which
/// [Pick.camera] hands to its `onError` and gallery fallback.
typedef PickCameraCapture = Future<XFile?> Function(PickCameraRequest request);

/// The photo capture of [Pick.useCapture]. Answers and throws as a
/// [PickCameraCapture] does, with a [MagicFile].
typedef PickPhotoCapture = Future<MagicFile?> Function(
  PickCameraRequest request,
);

/// The video capture of [Pick.useCapture]. Answers and throws as a
/// [PickPhotoCapture] does.
typedef PickVideoCapture = Future<MagicFile?> Function(
  PickVideoRequest request,
);

/// The Pick Facade.
///
/// A Laravel-style facade for file and image picking that integrates
/// seamlessly with the Magic Storage system, and for sharing a text through the
/// system share sheet.
///
/// ## Quick Start
///
/// ```dart
/// // Pick an image from gallery
/// final image = await Pick.image();
/// if (image != null) {
///   await image.store('avatars/user.jpg');
/// }
///
/// // Capture from camera
/// final photo = await Pick.camera();
///
/// // Pick any file
/// final file = await Pick.file(extensions: ['pdf', 'doc']);
/// ```
///
/// ## Platform Support
///
/// | Method | Android | iOS | Web | Desktop |
/// |--------|---------|-----|-----|---------|
/// | `image()` | ✅ | ✅ | ✅ | ✅ |
/// | `images()` | ✅ | ✅ | ✅ | ✅ |
/// | `camera()` | ✅ | ✅ | ✅ | ⚠️ |
/// | `video()` | ✅ | ✅ | ✅ | ✅ |
/// | `file()` | ✅ | ✅ | ✅ | ✅ |
/// | `files()` | ✅ | ✅ | ✅ | ✅ |
/// | `directory()` | ✅ | ✅ | ❌ | ✅ |
///
/// ⚠️ Desktop camera requires custom delegate setup, or a capture registered
/// with [useCapture].
class Pick {
  /// The image picker instance.
  static final ImagePicker _imagePicker = ImagePicker();

  /// The capture [camera] uses in place of `image_picker`, set by [useCapture]
  /// and [useCamera].
  static PickPhotoCapture? _photoCapture;

  /// The capture [recordVideo] uses in place of `image_picker`, set by
  /// [useCapture].
  static PickVideoCapture? _videoCapture;

  /// The container key [fake] binds its share sheet under.
  static const String _fakeShareSheetKey = 'magic_picker.share';

  // ---------------------------------------------------------------------------
  // Camera override
  // ---------------------------------------------------------------------------

  /// Lets the app take the photos of [camera] and the videos of [recordVideo]
  /// with its own camera screen, such as one built on `magic_camera`.
  ///
  /// The callers do not change: cancel, `onError` and `fallbackToGallery` work
  /// as they do with `image_picker`. A capture that is left out stays with
  /// `image_picker`, so `Pick.useCapture()` puts both back. Register it once,
  /// from a service provider's `boot()`.
  ///
  /// ```dart
  /// Pick.useCapture(
  ///   photo: (PickCameraRequest request) => openCamera(request),
  ///   video: (PickVideoRequest request) => openRecorder(request),
  /// );
  /// ```
  static void useCapture({PickPhotoCapture? photo, PickVideoCapture? video}) {
    _photoCapture = photo;
    _videoCapture = video;
  }

  /// Lets the app capture the photos of [camera] with its own camera screen,
  /// built on a package that answers an `XFile` (`camera`, for example). It
  /// takes the place of the photo capture of [useCapture], which answers a
  /// [MagicFile] and covers [recordVideo] too.
  ///
  /// On iOS `image_picker` opens `UIImagePickerController`, whose interface
  /// Apple supports in portrait only: a photo taken with the iPhone held
  /// sideways is still a landscape image, but the camera screen does not
  /// rotate with a landscape app. An app that needs a landscape camera screen
  /// registers a capture and keeps calling [camera]: the cancel, `onError` and
  /// `fallbackToGallery` behaviour stays the same. [recordVideo] is not
  /// affected.
  ///
  /// Pass `null` to go back to `image_picker`. Register it once, from a service
  /// provider's `boot()`.
  ///
  /// ```dart
  /// Pick.useCamera((PickCameraRequest request) {
  ///   // LandscapeCameraPage is the app's own screen; it pops with the photo,
  ///   // or with nothing when the user closes it.
  ///   return MagicRouter.instance.navigatorKey.currentState!.push<XFile>(
  ///     PageRouteBuilder<XFile>(
  ///       pageBuilder: (context, _, _) => LandscapeCameraPage(request: request),
  ///     ),
  ///   );
  /// });
  /// ```
  static void useCamera(PickCameraCapture? capture) {
    _photoCapture = capture == null
        ? null
        : (PickCameraRequest request) async =>
              (await capture(request))?.toMagicFile();
  }

  // ---------------------------------------------------------------------------
  // Image Picking
  // ---------------------------------------------------------------------------

  /// Pick a single image from the gallery.
  ///
  /// **Parameters:**
  /// - [maxWidth]: Maximum width of the picked image.
  /// - [maxHeight]: Maximum height of the picked image.
  /// - [imageQuality]: Quality of the picked image (0-100).
  ///
  /// **Returns:** A `MagicFile` or `null` if cancelled.
  ///
  /// ```dart
  /// final image = await Pick.image(maxWidth: 800, imageQuality: 80);
  /// if (image != null) {
  ///   await image.store('photos/profile.jpg');
  /// }
  /// ```
  static Future<MagicFile?> image({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
  }) async {
    final xFile = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );

    return xFile != null ? await xFile.toMagicFile() : null;
  }

  /// Pick multiple images from the gallery.
  ///
  /// **Returns:** A list of `MagicFile` (empty if cancelled).
  ///
  /// ```dart
  /// final images = await Pick.images();
  /// for (final img in images) {
  ///   await img.storeAs('gallery');
  /// }
  /// ```
  static Future<List<MagicFile>> images({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
  }) async {
    final xFiles = await _imagePicker.pickMultiImage(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );

    return Future.wait(xFiles.map((XFile xFile) => xFile.toMagicFile()));
  }

  /// Capture a photo using the camera.
  ///
  /// **Parameters:**
  /// - [preferredCamera]: Front or back camera.
  /// - [maxWidth]: Maximum width of the captured photo.
  /// - [maxHeight]: Maximum height of the captured photo.
  /// - [imageQuality]: Quality of the captured image (0-100).
  /// - [fallbackToGallery]: If true, falls back to gallery picker when camera
  ///   fails or is unavailable. Default: false.
  /// - [onError]: Callback invoked when camera fails. Receives the exception.
  ///   If [fallbackToGallery] is true, this is called before falling back.
  ///
  /// **Returns:** A `MagicFile` or `null` if cancelled.
  ///
  /// ```dart
  /// // Basic usage
  /// final photo = await Pick.camera(preferredCamera: CameraDevice.front);
  ///
  /// // With gallery fallback (e.g., when camera permission denied)
  /// final photo = await Pick.camera(
  ///   fallbackToGallery: true,
  ///   onError: (e) => print('Camera failed: $e, falling back to gallery'),
  /// );
  ///
  /// // Handle errors without fallback
  /// final photo = await Pick.camera(
  ///   onError: (e) => showSnackbar('Camera unavailable: $e'),
  /// );
  /// ```
  static Future<MagicFile?> camera({
    CameraDevice preferredCamera = CameraDevice.rear,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    bool fallbackToGallery = false,
    void Function(Object error)? onError,
  }) async {
    try {
      final MagicFile? photo = await (_photoCapture ?? _systemPhoto)(
        PickCameraRequest(
          preferredCamera: preferredCamera,
          maxWidth: maxWidth,
          maxHeight: maxHeight,
          imageQuality: imageQuality,
        ),
      );

      // User cancelled camera - check if we should fallback
      if (photo == null && fallbackToGallery) {
        // Awaited, not just returned: an un-awaited future escapes this try
        // block, so a failure inside the gallery fallback would never reach the
        // `catch` below and `onError` would never fire.
        return await image(
          maxWidth: maxWidth,
          maxHeight: maxHeight,
          imageQuality: imageQuality,
        );
      }

      return photo;
    } catch (e) {
      // Call error callback if provided
      onError?.call(e);

      // Fallback to gallery if enabled
      if (fallbackToGallery) {
        return image(
          maxWidth: maxWidth,
          maxHeight: maxHeight,
          imageQuality: imageQuality,
        );
      }

      // Re-throw if not handling
      if (onError == null) {
        rethrow;
      }

      return null;
    }
  }

  static Future<MagicFile?> _systemPhoto(PickCameraRequest request) async {
    final XFile? xFile = await _imagePicker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: request.preferredCamera,
      maxWidth: request.maxWidth,
      maxHeight: request.maxHeight,
      imageQuality: request.imageQuality,
    );

    return xFile?.toMagicFile();
  }

  /// Pick a single image or video from the gallery.
  ///
  /// Allows the user to select either an image or video.
  ///
  /// ```dart
  /// final media = await Pick.media();
  /// print(media?.isVideo); // true or false
  /// ```
  static Future<MagicFile?> media({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
  }) async {
    final xFile = await _imagePicker.pickMedia(
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );

    return xFile != null ? await xFile.toMagicFile() : null;
  }

  // ---------------------------------------------------------------------------
  // Video Picking
  // ---------------------------------------------------------------------------

  /// Pick a video from the gallery.
  ///
  /// **Parameters:**
  /// - [maxDuration]: Maximum duration of the video.
  ///
  /// ```dart
  /// final video = await Pick.video(maxDuration: Duration(seconds: 30));
  /// await video?.store('videos/clip.mp4');
  /// ```
  static Future<MagicFile?> video({Duration? maxDuration}) async {
    final xFile = await _imagePicker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: maxDuration,
    );

    return xFile != null ? await xFile.toMagicFile() : null;
  }

  /// Record a video using the camera.
  ///
  /// **Parameters:**
  /// - [preferredCamera]: Front or back camera.
  /// - [maxDuration]: Maximum duration of the video.
  /// - [fallbackToGallery]: If true, falls back to gallery picker when camera
  ///   fails or is unavailable. Default: false.
  /// - [onError]: Callback invoked when camera fails.
  ///
  /// ```dart
  /// // Basic usage
  /// final recording = await Pick.recordVideo(maxDuration: Duration(minutes: 1));
  ///
  /// // With gallery fallback
  /// final video = await Pick.recordVideo(
  ///   fallbackToGallery: true,
  ///   onError: (e) => print('Camera failed: $e'),
  /// );
  /// ```
  static Future<MagicFile?> recordVideo({
    CameraDevice preferredCamera = CameraDevice.rear,
    Duration? maxDuration,
    bool fallbackToGallery = false,
    void Function(Object error)? onError,
  }) async {
    try {
      final MagicFile? clip = await (_videoCapture ?? _systemVideo)(
        PickVideoRequest(
          preferredCamera: preferredCamera,
          maxDuration: maxDuration,
        ),
      );

      // User cancelled - check if we should fallback
      if (clip == null && fallbackToGallery) {
        // Awaited for the same reason as the image fallback above.
        return await video(maxDuration: maxDuration);
      }

      return clip;
    } catch (e) {
      onError?.call(e);

      if (fallbackToGallery) {
        return video(maxDuration: maxDuration);
      }

      if (onError == null) {
        rethrow;
      }

      return null;
    }
  }

  static Future<MagicFile?> _systemVideo(PickVideoRequest request) async {
    final XFile? xFile = await _imagePicker.pickVideo(
      source: ImageSource.camera,
      preferredCameraDevice: request.preferredCamera,
      maxDuration: request.maxDuration,
    );

    return xFile?.toMagicFile();
  }

  // ---------------------------------------------------------------------------
  // Lost Data
  // ---------------------------------------------------------------------------

  /// Recovers the photos and videos of a pick that Android lost by closing the
  /// app behind the camera or the gallery.
  ///
  /// The `Future` of the original pick never completes in the restarted app;
  /// `image_picker` keeps the result and hands it out **once**. Call this once
  /// at start, after the first frame and before the next pick. Android saves a
  /// camera photo or video only once its media scan is done, so an empty answer
  /// can be too early; asking again before the next pick is safe. Nothing says
  /// what the file was picked for, so the app has to remember that itself
  /// before it opens a picker.
  ///
  /// Only picks made through `image_picker` are kept: not [file], [files] or
  /// the photo or video of a [useCapture] or [useCamera] capture built on
  /// another package.
  ///
  /// **Returns:** The recovered files, empty when nothing was lost. On iOS, the
  /// web and desktop it is always empty and the plugin is not called.
  ///
  /// **Failure:** A lost pick that had failed, or a failed retrieval, goes to
  /// [onError] and answers an empty list. `image_picker_android` 0.8.13 drops
  /// a lost pick that had failed, so there only the empty list tells. A recovered file that cannot be read
  /// goes there too, and the readable ones are still returned. Without
  /// [onError] the first failure is thrown and, as the plugin hands the files
  /// out once, the rest are lost with it.
  ///
  /// ```dart
  /// final recovered = await Pick.lost(
  ///   onError: (e) => print('Lost pick failed: $e'),
  /// );
  /// ```
  static Future<List<MagicFile>> lost({
    void Function(Object error)? onError,
  }) async {
    // The other platforms have no implementation and throw, and the web reports
    // the platform of the browser, so it needs its own check.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return <MagicFile>[];
    }

    final LostDataResponse response;
    try {
      response = await _imagePicker.retrieveLostData();
      final exception = response.exception;
      if (exception != null) throw exception;
    } catch (e) {
      if (onError == null) {
        rethrow;
      }

      onError(e);

      return <MagicFile>[];
    }

    final List<MagicFile> files = <MagicFile>[];
    for (final XFile xFile in response.files ?? [?response.file]) {
      try {
        files.add(await xFile.toMagicFile());
      } catch (e) {
        if (onError == null) {
          rethrow;
        }

        onError(e);
      }
    }

    return files;
  }

  // ---------------------------------------------------------------------------
  // File Picking
  // ---------------------------------------------------------------------------

  /// Pick a single file with optional extension filtering.
  ///
  /// Bytes are read on demand through [MagicFile.readAsBytes] rather than
  /// eagerly at pick time, so a large selection costs nothing until it is
  /// stored or uploaded.
  ///
  /// **Parameters:**
  /// - [extensions]: List of allowed extensions (without dot).
  ///
  /// ```dart
  /// final pdf = await Pick.file(extensions: ['pdf']);
  /// await pdf?.store('documents/report.pdf');
  /// ```
  static Future<MagicFile?> file({List<String>? extensions}) async {
    final file = await FilePicker.pickFile(
      type: extensions != null ? FileType.custom : FileType.any,
      allowedExtensions: extensions,
    );

    return file != null ? await _platformFileToMagicFile(file) : null;
  }

  /// Pick multiple files with optional extension filtering.
  ///
  /// Returns an empty list when the user cancels.
  ///
  /// ```dart
  /// final docs = await Pick.files(extensions: ['pdf', 'doc', 'docx']);
  /// for (final doc in docs) {
  ///   await doc.storeAs('uploads');
  /// }
  /// ```
  static Future<List<MagicFile>> files({List<String>? extensions}) async {
    final files = await FilePicker.pickFiles(
      type: extensions != null ? FileType.custom : FileType.any,
      allowedExtensions: extensions,
    );

    return Future.wait(files.map(_platformFileToMagicFile));
  }

  /// Pick a directory.
  ///
  /// Returns the [Uri] of the directory, or null if cancelled. On Android it
  /// is the `content://` tree uri the Storage Access Framework grants access
  /// through, which is not a path; on the other platforms it is a `file` uri,
  /// so [Uri.toFilePath] gives the path, with a trailing separator. Check the
  /// scheme before reading one. On Android a failed pick throws instead of
  /// returning null; on the other platforms a failure can return null too.
  ///
  /// By default the Android grant is transient and read only: the uri is
  /// readable until the app stops. To write into the directory or reopen it
  /// after a restart, pass `FilePickerAndroidOptions` from the
  /// `android_file_picker` package as [androidOptions]; the other platforms
  /// ignore it.
  ///
  /// **Note:** Not supported on Web.
  ///
  /// ```dart
  /// final directory = await Pick.directory();
  /// if (directory != null && directory.isScheme('file')) {
  ///   print('Selected: ${directory.toFilePath()}');
  /// }
  /// ```
  static Future<Uri?> directory({
    AndroidOptions androidOptions = const AndroidOptions(),
  }) {
    return FilePicker.pickDirectory(androidOptions: androidOptions);
  }

  /// Open a save file dialog.
  ///
  /// Returns the [Uri] the file was written to, or null if cancelled. The
  /// scheme is platform-dependent: `file` on desktop and iOS; on Android the
  /// plugin answers only the path part of the Storage Access Framework
  /// document uri, so the [Uri] has no scheme and is not a path you can open.
  /// The web downloads the file through the browser and always returns null.
  /// Read [Uri.toFilePath] only after checking for a `file` scheme.
  ///
  /// **Parameters:**
  /// - [fileName]: File name to save as, extension included.
  /// - [bytes]: Bytes to write to the file.
  /// - [mimeType]: Content type to register the file under. Derived from
  ///   [fileName]'s extension when omitted, falling back to
  ///   `application/octet-stream`. Android SAF and the web browser both key
  ///   the file association off this value.
  /// - [dialogTitle]: Title of the save dialog.
  ///
  /// ```dart
  /// final savedTo = await Pick.saveFile(
  ///   fileName: 'report.pdf',
  ///   bytes: pdfBytes,
  /// );
  /// ```
  static Future<Uri?> saveFile({
    required String fileName,
    required Uint8List bytes,
    String? mimeType,
    String? dialogTitle,
  }) {
    return FilePicker.saveFile(
      dialogTitle: dialogTitle,
      fileName: fileName,
      bytes: bytes,
      mimeType:
          mimeType ??
          mimeTypeForFileName(fileName) ??
          'application/octet-stream',
    );
  }

  // ---------------------------------------------------------------------------
  // Sharing
  // ---------------------------------------------------------------------------

  /// Shares [text], a link included, through the system share sheet.
  ///
  /// **Parameters:**
  /// - [text]: What to share. `share_plus` throws an [ArgumentError] for an
  ///   empty one.
  /// - [subject]: The subject of an email or message built from the share,
  ///   where the platform takes one. Pass null for a blank one: iOS refuses to
  ///   open for an empty subject.
  /// - [origin]: The rect, in global coordinates, of the control that was
  ///   tapped. An iPad needs it to anchor the popover there (without it the
  ///   popover points at the centre of the screen); a Mac positions the picker
  ///   at it. Ignored elsewhere.
  ///
  /// Completes without an error when the user closes the sheet. A completed
  /// call does not say that anything was sent.
  ///
  /// **Failure:** A platform failure throws. The web, the macOS picker and the
  /// Windows 10 1809 and later share UI report none. Linux and older Windows have no
  /// sheet and open a `mailto:` link instead, as the web does where the browser
  /// cannot share.
  ///
  /// ```dart
  /// await Pick.shareText('https://example.com/@me', origin: buttonRect);
  /// ```
  static Future<void> shareText(
    String text, {
    String? subject,
    Rect? origin,
  }) async {
    final PickShareAnswer share = Magic.bound(_fakeShareSheetKey)
        ? Magic.make<FakeShareSheet>(_fakeShareSheetKey).share
        : openShareSheet;

    // The result is dropped: closing the sheet is not an error.
    await share(
      ShareParams(text: text, subject: subject, sharePositionOrigin: origin),
    );
  }

  /// Replaces the share sheet behind [shareText] for a test and returns the
  /// [FakeShareSheet] to assert on. The pickers are not faked.
  ///
  /// [answer] runs for each share; throw from it to fake a failed sheet.
  /// [unfake] removes the fake, and so does `Magic.flush()`.
  ///
  /// ```dart
  /// final sheet = Pick.fake();
  ///
  /// await Pick.shareText('https://example.com/@me');
  ///
  /// sheet.assertSharedText((text) => text.contains('example.com'));
  /// ```
  static FakeShareSheet fake([PickShareAnswer? answer]) {
    final FakeShareSheet sheet = FakeShareSheet(answer);
    Magic.app.setInstance(_fakeShareSheetKey, sheet);

    return sheet;
  }

  /// Puts the real share sheet back behind [shareText].
  static void unfake() => Magic.app.removeInstance(_fakeShareSheetKey);

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Convert PlatformFile (from file_picker) to MagicFile.
  ///
  /// Size comes from [PlatformFile.length] rather than [PlatformFile.lengthSync]
  /// because the Windows and Linux pickers return a path and no size, so the
  /// synchronous reading is null for every desktop pick. `length()` returns the
  /// size the picker reported when there is one (web and Android always report
  /// it) and stats the file when there is not, so it costs I/O only where the
  /// alternative was no answer at all.
  ///
  /// A file removed or made unreadable between the pick and this call maps to
  /// a null size, so callers guarding an upload limit must treat a null size as
  /// unknown; see the same warning on [MagicFile.size].
  static Future<MagicFile> _platformFileToMagicFile(PlatformFile file) async {
    return MagicFile(
      path: file.path,
      name: file.name,
      size: await file.length(),
      mimeType: mimeTypeForFileName(file.name),
      bytesReader: file.readAsBytes,
    );
  }
}
