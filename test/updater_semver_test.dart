import 'package:dearly/core/updater/semver.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('stable version precedence', () {
    for (final (local, remote, order) in [
      ('0.9.99', 'v1.0.0', 1),
      ('2.9.12', '2.10.0', 1),
      ('1.0.9', 'v1.0.10', 1),
      ('v0.1.0+42', 'v0.1.1+1', 1),
      ('0.1.0', '0.1.0', 0),
      ('0.1.0+1', 'v0.1.0+99', 0),
      ('v3.0.0+build.5', '3.0.0', 0),
      ('10.0.0', 'v9.99.99', -1),
      ('1.10.0', 'v1.9.100', -1),
      ('v2.3.11', '2.3.9+999', -1),
    ]) {
      test('$remote compared with $local gives $order', () {
        final current = SemVer.tryParse(local)!;
        final candidate = SemVer.tryParse(remote)!;
        expect(candidate.compareTo(current).sign, order);
        expect(current.compareTo(candidate).sign, -order);
      });
    }
  });

  test('normalizes the version used for the pill and file name', () {
    expect(SemVer.tryParse('v0.1.2+123').toString(), '0.1.2');
  });

  for (final value in [
    '',
    'v',
    'vv1.2.3',
    '1.2',
    '1.2.3.4',
    '01.2.3',
    '1.02.3',
    '1.2.03',
    '1.2.-3',
    'v1.0.0-rc.1',
    '2.0.0-beta+2',
    '1.0.0+',
    '1.0.0+build..2',
    '1x2x3',
    ' 1.2.3',
    '1.2.3\n',
    '9999999999999999999999.0.0',
  ]) {
    test('rejects invalid or unstable version "$value"', () {
      expect(SemVer.tryParse(value), isNull);
    });
  }
}
