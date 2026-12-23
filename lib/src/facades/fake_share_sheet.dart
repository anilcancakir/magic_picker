import 'package:share_plus/share_plus.dart' show ShareParams;

/// Stands in for `SharePlus.instance.share` behind a faked `Pick.shareText`.
///
/// `Pick.shareText` drops what the sheet answers, so there is nothing to return.
typedef PickShareAnswer = Future<void> Function(ShareParams params);

/// The share sheet `Pick.fake` installs: it records what `Pick.shareText` hands
/// over and opens nothing.
///
/// It takes the place of `share_plus`, so the argument checks of `share_plus`
/// (an empty text) do not run against it.
class FakeShareSheet {
  /// [_answer] runs after a share is recorded; a throw from it reaches the
  /// caller of `Pick.shareText` as a failed sheet would.
  FakeShareSheet([this._answer]);

  final PickShareAnswer? _answer;
  final List<ShareParams> _shared = <ShareParams>[];

  /// What was shared, oldest first, including shares whose answer threw.
  List<ShareParams> get shared => List<ShareParams>.unmodifiable(_shared);

  /// Records [params], then waits for the answer when one was given.
  Future<void> share(ShareParams params) async {
    _shared.add(params);

    await _answer?.call(params);
  }

  /// Asserts that the text of at least one share satisfies [predicate].
  ///
  /// Throws an [AssertionError] that lists the shared texts otherwise.
  void assertSharedText(bool Function(String text) predicate) {
    final List<String> texts = <String>[
      for (final ShareParams params in _shared) ?params.text,
    ];
    if (texts.any(predicate)) return;

    throw AssertionError(
      texts.isEmpty
          ? 'Expected a shared text matching the predicate, but nothing was '
                'shared.'
          : 'Expected a shared text matching the predicate, but the shared '
                'texts were: ${texts.map((String text) => '"$text"').join(', ')}.',
    );
  }
}
