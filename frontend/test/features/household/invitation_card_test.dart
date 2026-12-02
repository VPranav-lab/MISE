import 'package:flutter_test/flutter_test.dart';
import 'package:mise/features/household/models/household_user.dart';
import 'package:mise/features/household/models/invitation.dart';
import 'package:mise/features/household/widgets/invitation_card.dart';
import 'package:mise/widgets/atoms/mise_button.dart';

import '../../helpers/host.dart';

const _kane = HouseholdUser(
  id: 'k',
  username: 'kane_mise',
  firstName: 'Kane',
  lastName: 'Walker',
);

final _invitation = Invitation(
  id: 'i1',
  householdId: 'h1',
  householdName: 'Paradise Household',
  inviter: _kane,
  invitee: _kane,
  status: InvitationStatus.pending,
  createdAt: DateTime(2026, 12, 1),
);

void main() {
  testWidgets('shows the household and inviter, and reports answers', (
    tester,
  ) async {
    final answers = <String>[];
    await tester.pumpWidget(
      host(
        InvitationCard(
          invitation: _invitation,
          onAccept: () => answers.add('accept'),
          onDecline: () => answers.add('decline'),
        ),
      ),
    );

    expect(find.text('Paradise Household'), findsOneWidget);
    expect(find.text('Invited by Kane Walker (@kane_mise)'), findsOneWidget);

    await tester.tap(find.widgetWithText(MiseButton, 'Decline'));
    await tester.tap(find.widgetWithText(MiseButton, 'Accept'));
    expect(answers, ['decline', 'accept']);
  });

  testWidgets('both buttons are disabled while an answer is sent', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        InvitationCard(
          invitation: _invitation,
          enabled: false,
          onAccept: () {},
          onDecline: () {},
        ),
      ),
    );

    final buttons = tester.widgetList<MiseButton>(find.byType(MiseButton));
    expect(buttons.every((b) => b.onPressed == null), isTrue);
  });
}
