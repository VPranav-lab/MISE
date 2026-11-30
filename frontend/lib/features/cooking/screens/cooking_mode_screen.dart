import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../../core/theme/mise_colors.dart';
import '../../../core/theme/mise_icons.dart';
import '../../../core/theme/mise_spacing.dart';
import '../../../core/theme/mise_text.dart';
import '../../../widgets/atoms/mise_button.dart';
import '../../../widgets/atoms/mise_chip.dart';
import '../../../widgets/atoms/mise_progress_bar.dart';
import '../../../widgets/molecules/back_link.dart';
import '../../../widgets/molecules/mise_card.dart';
import '../../../widgets/molecules/section_header.dart';
import '../../recipes/models/recipe.dart';
import '../../recipes/recipes_controller.dart';
import '../cooking_controller.dart';
import '../voice_service.dart';

/// Creates the voice service of a cooking session (replaced in tests).
typedef VoiceServiceFactory = VoiceService Function();

/// UI-05 Cooking Mode for one recipe.
class CookingModeScreen extends StatelessWidget {
  const CookingModeScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  Widget build(BuildContext context) {
    final recipe = context.select<RecipesController, Recipe?>(
      (r) => r.matchFor(recipeId)?.recipe,
    );
    if (recipe == null) {
      return const Scaffold(
        body: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(MiseSpacing.screenHorizontal),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BackLink(label: 'Back to Recipe'),
                Text('This recipe was not found.', style: MiseText.bodySmall),
              ],
            ),
          ),
        ),
      );
    }
    return ChangeNotifierProvider(
      create: (context) => CookingController(
        recipe: recipe,
        voice: context.read<VoiceServiceFactory>()(),
      ),
      child: const _CookingView(),
    );
  }
}

class _CookingView extends StatefulWidget {
  const _CookingView();

  @override
  State<_CookingView> createState() => _CookingViewState();
}

class _CookingViewState extends State<_CookingView> {
  @override
  void initState() {
    super.initState();
    // FR6: the screen stays on while cooking with messy hands.
    WakelockPlus.enable().catchError((Object _) {});
  }

  @override
  void dispose() {
    WakelockPlus.disable().catchError((Object _) {});
    super.dispose();
  }

  void _finish() {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger.showSnackBar(const SnackBar(content: Text('Enjoy your meal!')));
  }

  @override
  Widget build(BuildContext context) {
    final cooking = context.watch<CookingController>();
    final step = cooking.step;
    const gap = SizedBox(height: MiseSpacing.md);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            MiseSpacing.screenHorizontal,
            MiseSpacing.lg,
            MiseSpacing.screenHorizontal,
            MiseSpacing.xxl,
          ),
          children: [
            const BackLink(label: 'Back to Recipe'),
            const SizedBox(height: MiseSpacing.sm),
            Semantics(
              header: true,
              child: const Text('Cooking Mode', style: MiseText.h2),
            ),
            Text(cooking.recipe.title, style: MiseText.caption),
            const SectionHeader('Choose how to cook'),
            Row(
              children: [
                Expanded(
                  child: MiseChip(
                    label: 'Manual',
                    expand: true,
                    selected: cooking.mode == CookingMode.manual,
                    onTap: () => cooking.setMode(CookingMode.manual),
                  ),
                ),
                const SizedBox(width: MiseSpacing.sm),
                Expanded(
                  child: MiseChip(
                    label: cooking.startingVoice ? 'Starting…' : 'Voice',
                    expand: true,
                    selected: cooking.mode == CookingMode.voice,
                    onTap: () => cooking.setMode(CookingMode.voice),
                  ),
                ),
              ],
            ),
            const SizedBox(height: MiseSpacing.lg),
            Text(
              'STEP ${cooking.stepIndex + 1} OF ${cooking.stepCount}',
              textAlign: TextAlign.center,
              style: MiseText.bodySmall.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: MiseSpacing.sm),
            MiseProgressBar(
              value: cooking.progress,
              semanticLabel:
                  'Step ${cooking.stepIndex + 1} of ${cooking.stepCount}',
            ),
            const SizedBox(height: MiseSpacing.lg),
            MiseCard(
              padding: const EdgeInsets.all(MiseSpacing.lg),
              child: Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('CURRENT INSTRUCTION', style: MiseText.section),
                    const SizedBox(height: MiseSpacing.sm),
                    Text(step.title, style: MiseText.h2.copyWith(fontSize: 20)),
                    const SizedBox(height: MiseSpacing.xs),
                    // Large text: readable from a distance while cooking.
                    Text(
                      step.instruction,
                      style: MiseText.body.copyWith(fontSize: 20),
                    ),
                  ],
                ),
              ),
            ),
            gap,
            _VoiceStatusCard(cooking: cooking),
            const SectionHeader('Manual controls'),
            Row(
              children: [
                Expanded(
                  child: MiseButton(
                    label: '‹ Back',
                    variant: MiseButtonVariant.secondary,
                    onPressed: cooking.isFirst ? null : cooking.back,
                  ),
                ),
                const SizedBox(width: MiseSpacing.sm),
                Expanded(
                  child: MiseButton(
                    label: 'Repeat',
                    variant: MiseButtonVariant.secondary,
                    onPressed: cooking.repeat,
                  ),
                ),
                const SizedBox(width: MiseSpacing.sm),
                Expanded(
                  child: MiseButton(
                    label: 'Next ›',
                    onPressed: cooking.isLast ? null : cooking.next,
                  ),
                ),
              ],
            ),
            gap,
            MiseButton(
              label: 'Finish Cooking',
              onPressed: cooking.isLast ? _finish : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _VoiceStatusCard extends StatelessWidget {
  const _VoiceStatusCard({required this.cooking});

  final CookingController cooking;

  @override
  Widget build(BuildContext context) {
    final listening = cooking.mode == CookingMode.voice;
    final message =
        cooking.voiceMessage ??
        (listening ? 'Listening…' : 'Tap Voice mode to start listening');
    return MiseCard(
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: listening ? MiseColors.primary : MiseColors.secondary,
              shape: BoxShape.circle,
            ),
            child: Icon(
              MiseIcons.mic,
              color: listening ? MiseColors.onPrimary : MiseColors.primary,
            ),
          ),
          const SizedBox(width: MiseSpacing.md),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Voice status', style: MiseText.h3),
                  Text(message, style: MiseText.caption),
                  if (listening) ...[
                    Text(
                      'Say "next step", "repeat" or "back"',
                      style: MiseText.caption,
                    ),
                    if (cooking.lastHeard != null)
                      Text(
                        'Last heard: "${cooking.lastHeard}"',
                        style: MiseText.caption,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
