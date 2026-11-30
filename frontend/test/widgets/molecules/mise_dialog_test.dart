import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mise/widgets/molecules/mise_dialog.dart';

import '../../helpers/host.dart';

/// Opens the confirm dialog from a button and records its answer.
Future<List<bool>> _openConfirm(WidgetTester tester) async {
  final answers = <bool>[];
  await tester.pumpWidget(
    host(
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => answers.add(
            await showConfirmDialog(
              context,
              message: 'Are you sure you want to delete Rice?',
            ),
          ),
          child: const Text('delete'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('delete'));
  await tester.pumpAndSettle();
  return answers;
}

void main() {
  testWidgets('confirm dialog returns true on Delete', (tester) async {
    final answers = await _openConfirm(tester);
    expect(find.text('Are you sure you want to delete Rice?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(answers, [true]);
  });

  testWidgets('confirm dialog returns false on Cancel', (tester) async {
    final answers = await _openConfirm(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(answers, [false]);
  });

  testWidgets('confirm dialog returns false when dismissed outside', (
    tester,
  ) async {
    final answers = await _openConfirm(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(answers, [false]);
  });

  testWidgets('MiseDialog close button pops it', (tester) async {
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const MiseDialog(
                title: 'Filter pantry items',
                child: Text('chips'),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Filter pantry items'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Filter pantry items'), findsNothing);
  });
}
