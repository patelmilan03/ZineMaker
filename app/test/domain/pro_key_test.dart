import 'package:flutter_test/flutter_test.dart';
import 'package:zinemaker/domain/core/pro_key.dart';

void main() {
  test('adds hyphens while typing', () {
    expect(formatProKey(''), '');
    expect(formatProKey('z'), 'Z');
    expect(formatProKey('zm'), 'ZM');
    expect(formatProKey('zma'), 'ZM-A');
    expect(formatProKey('ZM-ABCDE'), 'ZM-ABCD-E');
    expect(formatProKey('a'), 'ZM-A');
  });
  test('reformats pastes with or without hyphens and spaces', () {
    expect(formatProKey(' zm abcd efgh jklm npqr '), 'ZM-ABCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ABCDEFGHJKLMNPQR'), 'ZM-ABCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ZMCDEFGHJKLMNPQR'), 'ZM-ZMCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ZM-ZMCD-EFGH-JKLM-NPQR'), 'ZM-ZMCD-EFGH-JKLM-NPQR');
    expect(formatProKey('ZM-ABCD-EFGH-JKLM-NPQRXYZ'), 'ZM-ABCD-EFGH-JKLM-NPQR');
  });
}
