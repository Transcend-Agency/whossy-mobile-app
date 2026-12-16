import 'package:flutter_test/flutter_test.dart';
import 'package:whossy_app/common/utils/utils.dart';
import 'package:whossy_app/feature/home/preferences/data/source/options.dart';

void main() {
  // Profiles store the position, and the web app's list uses the same order:
  // moving an option would change what people have saved.
  test('marital status keeps its saved positions', () {
    expect(
      MaritalStatus.values.map((m) => m.name),
      ['Single', 'Taken', 'Open', 'Divorced', 'Widowed'],
    );
    expect(indexToMaritalStatus(3), MaritalStatus.divorced);
    expect(indexToMaritalStatus(4), MaritalStatus.widowed);
  });

  test('every marital status can be picked', () {
    expect(
      Options.maritalStatusOptions.map((o) => o.value),
      MaritalStatus.values,
    );
  });
}
