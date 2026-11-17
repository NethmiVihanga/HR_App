import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:i4matrix_hr/ui/screens/common/profile_photo.dart';

void main() {
  test('a wide photo becomes a small centred square JPEG', () {
    final wide = img.Image(width: 900, height: 500);
    img.fill(wide, color: img.ColorRgb8(30, 136, 199));
    final out = squarePhoto(Uint8List.fromList(img.encodePng(wide)))!;

    expect(out.sublist(0, 2), [0xFF, 0xD8], reason: 'JPEG');
    final decoded = img.decodeJpg(out)!;
    expect((decoded.width, decoded.height), (320, 320));
    expect(out.length, lessThan(60000), reason: 'small enough to upload fast');
  });

  test('a file that is not an image is rejected', () {
    expect(squarePhoto(Uint8List.fromList(List.filled(200, 7))), isNull);
  });
}
