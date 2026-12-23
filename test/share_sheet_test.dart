import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart';
import 'package:magic_picker/magic_picker.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const MethodChannel channel = MethodChannel(
    'dev.fluttercommunity.plus/share',
  );
  late List<Map<Object?, Object?>> sent;

  setUp(() async {
    MagicApp.reset();
    Magic.flush();
    sent = <Map<Object?, Object?>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          sent.add(call.arguments as Map<Object?, Object?>);

          return null;
        });
    await PickerServiceProvider(MagicApp.instance).boot();
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    LocalAdapterContract.downloadHandler = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  // The native side keeps a field until a call sends it again.
  test('on Windows a text clears the file of an earlier download', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;

    await LocalAdapterContract.downloadHandler!('/tmp/report.pdf', 'r.pdf');
    await Pick.shareText('https://example.com/@me');

    expect(sent.last['text'], 'https://example.com/@me');
    expect(sent.last['subject'], '');
    expect(sent.last['paths'], isEmpty);
    expect(sent.last['mimeTypes'], isEmpty);
  });

  test('on Windows a download clears an earlier text and subject', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;

    await Pick.shareText('hello', subject: 'Hi');
    await LocalAdapterContract.downloadHandler!('/tmp/report.pdf', 'r.pdf');

    expect(sent.last['paths'], <String>['/tmp/report.pdf']);
    expect(sent.last['text'], '');
    expect(sent.last['subject'], '');
  });

  for (final TargetPlatform platform in <TargetPlatform>[
    TargetPlatform.windows,
    TargetPlatform.android,
  ]) {
    test('an empty text is refused on ${platform.name}', () async {
      debugDefaultTargetPlatformOverride = platform;

      await expectLater(Pick.shareText(''), throwsArgumentError);
      expect(sent, isEmpty);
    });
  }

  test('elsewhere only what was given is sent', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    await Pick.shareText('hello');

    expect(sent.single, <String, Object?>{'text': 'hello'});
  });
}
