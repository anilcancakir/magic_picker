import 'dart:ui' show Rect;

import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart' show Magic, MagicApp;
import 'package:magic_picker/magic_picker.dart';
import 'package:share_plus/share_plus.dart' show ShareResult, ShareResultStatus;

/// A failed assertion whose message contains every one of [parts].
Matcher _failsNaming(List<String> parts) => throwsA(
  isA<AssertionError>().having(
    (AssertionError error) => '${error.message}',
    'message',
    allOf(parts.map(contains).toList()),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const Rect origin = Rect.fromLTWH(10, 20, 30, 40);

  setUp(() {
    MagicApp.reset();
    Magic.flush();
  });

  group('Pick.shareText', () {
    test('hands the text, the subject and the origin to the sheet', () async {
      final FakeShareSheet sheet = Pick.fake();

      await Pick.shareText(
        'https://example.com/@me',
        subject: 'Find me here',
        origin: origin,
      );

      expect(sheet.shared.single.text, 'https://example.com/@me');
      expect(sheet.shared.single.subject, 'Find me here');
      expect(sheet.shared.single.sharePositionOrigin, origin);
    });

    test('leaves the subject and the origin unset by default', () async {
      final FakeShareSheet sheet = Pick.fake();

      await Pick.shareText('hello');

      expect(sheet.shared.single.subject, isNull);
      expect(sheet.shared.single.sharePositionOrigin, isNull);
    });

    test('completes when the sheet is dismissed', () async {
      Pick.fake(
        (_) async => const ShareResult('', ShareResultStatus.dismissed),
      );

      await expectLater(Pick.shareText('hello'), completes);
    });

    test('throws when the sheet fails', () async {
      final FakeShareSheet sheet = Pick.fake(
        (_) async => throw PlatformException(code: 'Share failed'),
      );

      await expectLater(
        Pick.shareText('hello'),
        throwsA(isA<PlatformException>()),
      );
      expect(sheet.shared, hasLength(1));
    });

    // share_plus rejects an empty text before it touches a platform channel, so
    // the error shows that the call reached the real share_plus.
    test('goes to share_plus when nothing is faked', () async {
      await expectLater(Pick.shareText(''), throwsArgumentError);
    });

    test('goes back to share_plus after unfake', () async {
      final FakeShareSheet sheet = Pick.fake();

      Pick.unfake();

      await expectLater(Pick.shareText(''), throwsArgumentError);
      expect(sheet.shared, isEmpty);
    });

    test('goes back to share_plus after Magic.flush', () async {
      final FakeShareSheet sheet = Pick.fake();

      Magic.flush();

      await expectLater(Pick.shareText(''), throwsArgumentError);
      expect(sheet.shared, isEmpty);
    });
  });

  group('FakeShareSheet.assertSharedText', () {
    test('passes when one shared text matches', () async {
      final FakeShareSheet sheet = Pick.fake();

      await Pick.shareText('first');
      await Pick.shareText('https://example.com/@me');

      sheet.assertSharedText((String text) => text.contains('example.com'));
    });

    test('names the shared texts when none matches', () async {
      final FakeShareSheet sheet = Pick.fake();

      await Pick.shareText('first');
      await Pick.shareText('second');

      expect(
        () => sheet.assertSharedText((String text) => text == 'third'),
        _failsNaming(<String>['"first"', '"second"']),
      );
    });

    test('says so when nothing was shared', () {
      final FakeShareSheet sheet = Pick.fake();

      expect(
        () => sheet.assertSharedText((String text) => true),
        _failsNaming(<String>['nothing was shared']),
      );
    });
  });
}
