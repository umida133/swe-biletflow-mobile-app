/// Client-side checks for event cover images; the same rules as the backend,
/// which also looks at the first bytes rather than the file name.
library;

import 'dart:typed_data';

const maxCoverBytes = 5 * 1024 * 1024;

enum CoverFormat {
  jpeg('jpg', 'jpeg'),
  png('png', 'png'),
  webp('webp', 'webp');

  const CoverFormat(this.extension, this.subtype);

  final String extension;

  /// The `image/...` media subtype.
  final String subtype;
}

/// The format of [bytes], or null when it is not JPEG, PNG or WebP.
CoverFormat? coverFormatOf(Uint8List bytes) {
  bool at(int offset, List<int> magic) {
    if (bytes.length < offset + magic.length) return false;
    for (var i = 0; i < magic.length; i++) {
      if (bytes[offset + i] != magic[i]) return false;
    }
    return true;
  }

  if (at(0, const [0xFF, 0xD8, 0xFF])) return CoverFormat.jpeg;
  if (at(0, const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return CoverFormat.png;
  }
  if (at(0, 'RIFF'.codeUnits) && at(8, 'WEBP'.codeUnits)) {
    return CoverFormat.webp;
  }
  return null;
}

/// Why [bytes] cannot be a cover (English message), or null when it can.
String? coverImageProblem(Uint8List bytes) {
  if (coverFormatOf(bytes) == null) {
    return 'Cover image must be JPEG, PNG or WebP';
  }
  if (bytes.length > maxCoverBytes) return 'Cover image must be at most 5 MB';
  return null;
}
