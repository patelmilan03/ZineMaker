// Friend Pro key input formatting: `ZM-ABCD-EFGH-JKLM-NPQR`. Port of
// web/src/core/prokey.ts.

const _bodyLen = 16;
const _group = 4;

/// Reformats whatever is in the key field: uppercases, drops spaces, hyphens
/// and other punctuation (so pastes with or without hyphens work), and puts
/// the hyphens back in the key's groups. A lone "Z" or "ZM" is left alone so
/// typing the prefix by hand works.
String formatProKey(String input) {
  var s = input.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  if (s.isEmpty) return '';
  if (s == 'Z' || s == 'ZM') return s;
  // A leading ZM is the prefix, unless the text is exactly one key body.
  if (s.startsWith('ZM') && s.length != _bodyLen) s = s.substring(2);
  if (s.length > _bodyLen) s = s.substring(0, _bodyLen);
  final groups = [for (var i = 0; i < s.length; i += _group) s.substring(i, i + _group > s.length ? s.length : i + _group)];
  return groups.isEmpty ? 'ZM' : 'ZM-${groups.join('-')}';
}
