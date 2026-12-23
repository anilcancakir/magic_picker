import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:share_plus/share_plus.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart'
    show SharePlatform;

/// Opens the platform share sheet with [params] and nothing else.
///
/// On Windows 10 1809 and later `share_plus` keeps the text, the subject and
/// the files of a share until a later call sends that field again, so a text
/// shared after a download would carry the downloaded file. There every one of
/// the three is sent on each call, empty when [params] has none. The platform
/// interface takes them empty; `SharePlus.share` refuses to.
Future<void> openShareSheet(ShareParams params) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) {
    await SharePlus.instance.share(params);

    return;
  }

  // The check `SharePlus.share` makes on every other platform.
  if (params.text case final String text when text.isEmpty) {
    throw ArgumentError('text provided, but cannot be empty');
  }

  await SharePlatform.instance.share(
    ShareParams(
      text: params.text ?? '',
      subject: params.subject ?? '',
      files: params.files ?? const <XFile>[],
      fileNameOverrides: params.fileNameOverrides,
      sharePositionOrigin: params.sharePositionOrigin,
    ),
  );
}
