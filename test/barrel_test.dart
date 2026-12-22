import 'package:flutter_test/flutter_test.dart';
import 'package:magic_picker/magic_picker.dart';

/// A host that asks for its own Android grant, written with the barrel only.
class _HostAndroidOptions extends AndroidOptions {
  const _HostAndroidOptions();
}

void main() {
  test('the barrel alone names every type in the signatures of Pick', () {
    const AndroidOptions options = _HostAndroidOptions();

    expect(options, isA<AndroidOptions>());
    expect(CameraDevice.values, contains(CameraDevice.rear));
    expect(XFile('photo.jpg').path, 'photo.jpg');
  });
}
