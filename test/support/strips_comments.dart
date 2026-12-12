/// Comment stripping shared by the two translation censuses, so they cannot disagree about what
/// counts as code.
///
/// IT IS STRING-AWARE, which is the whole difficulty: a `//` inside a string literal is not a
/// comment, and blanking it would destroy a real key. CLAUDE.md records eight censuses satisfied
/// or broken by prose about the thing they measure; a ninth was found in this repository on
/// 2026-12-01, where `'Discount'.tr` inside a note explaining that the call had been REMOVED kept
/// the key alive in a translation ratchet's baseline.
///
/// Newlines are preserved so a caller can still report line numbers.
String sourceWithoutComments(String src) {
  final out = StringBuffer();
  var i = 0;

  while (i < src.length) {
    final c = src[i];

    if (c == '"' || c == "'") {
      out.write(c);
      i++;
      while (i < src.length) {
        if (src[i] == r'\') {
          out.write(src.substring(i, (i + 2).clamp(0, src.length)));
          i += 2;
          continue;
        }
        final ch = src[i];
        out.write(ch);
        i++;
        if (ch == c || ch == '\n') break;
      }
      continue;
    }

    if (src.startsWith('//', i)) {
      var j = src.indexOf('\n', i);
      if (j < 0) j = src.length;
      out.write(' ' * (j - i));
      i = j;
      continue;
    }

    if (src.startsWith('/*', i)) {
      var j = src.indexOf('*/', i + 2);
      j = j < 0 ? src.length : j + 2;
      for (final ch in src.substring(i, j).split('')) {
        out.write(ch == '\n' ? '\n' : ' ');
      }
      i = j;
      continue;
    }

    out.write(c);
    i++;
  }

  return out.toString();
}
