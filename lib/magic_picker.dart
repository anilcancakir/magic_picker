/// File and image picking for Magic apps.
///
/// `Pick` opens the system pickers and answers with a `MagicFile`, and shares a
/// text through the share sheet; [PickerServiceProvider] routes
/// `Storage.download` to the share sheet on mobile, macOS and Windows and to
/// the save dialog on Linux. `AndroidOptions`,
/// `CameraDevice` and `XFile` are exported because they appear in this
/// package's own signatures.
library;

export 'package:file_picker/file_picker.dart' show AndroidOptions;
export 'package:image_picker/image_picker.dart' show CameraDevice, XFile;

export 'src/facades/fake_share_sheet.dart';
export 'src/facades/pick.dart';
export 'src/picker_service_provider.dart';
export 'src/storage/magic_file_xfile.dart';
