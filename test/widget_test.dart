import 'package:flutter_test/flutter_test.dart';
import 'package:labmusic/config/team_members.dart';

void main() {
  test('kTeamMembers contains valid entries with initials', () {
    expect(kTeamMembers, isNotEmpty);
    for (final member in kTeamMembers) {
      expect(member.name, isNotEmpty);
      expect(member.npm, isNotEmpty);
      expect(member.initials, isNotEmpty);
    }
  });
}
