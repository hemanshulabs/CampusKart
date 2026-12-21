import 'package:campus_kart/features/auth/data/demo_sign_in.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const emails = {
    'staff': 'person1@example.com',
    'supplier': 'person2@example.com',
    'supplier2': 'person4@example.com',
    'admin': 'person3@example.com',
  };
  String resolve(String input, {bool debug = true, String key = 'pk_test_x'}) =>
      signInIdentifier(input, debug: debug, key: key, emails: emails);

  test('short names and demo emails select the same Clerk identifier', () {
    for (final entry in emails.entries) {
      expect(resolve(entry.key), entry.value);
      expect(resolve(' ${entry.key.toUpperCase()}@demo.test '), entry.value);
    }
  });

  test('ordinary identifiers and unconfigured builds are unchanged', () {
    expect(resolve('staff@example.com'), 'staff@example.com');
    expect(resolve('supplier2', debug: false), 'supplier2');
    expect(resolve('supplier2', key: 'pk_live_x'), 'supplier2');
    expect(resolve('supplier20'), 'supplier20');
    expect(resolve('admin', debug: false), 'admin');
    expect(resolve('admin', key: 'pk_live_x'), 'admin');
    expect(
      signInIdentifier('admin', key: 'pk_test_x', emails: const {}),
      'admin',
    );
  });
}
