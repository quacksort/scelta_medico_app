import 'package:flutter/material.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';

class HowToSwitchSheet extends StatefulWidget {
  const HowToSwitchSheet({
    super.key,
    this.highlightUsl,
  });

  final UslArea? highlightUsl;

  static Future<void> show(
    BuildContext context, {
    UslArea? highlightUsl,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SelectionArea(
        child: HowToSwitchSheet(highlightUsl: highlightUsl),
      ),
    );
  }

  @override
  State<HowToSwitchSheet> createState() => _HowToSwitchSheetState();
}

class _HowToSwitchSheetState extends State<HowToSwitchSheet> {
  late UslArea _selectedUsl;

  @override
  void initState() {
    super.initState();
    _selectedUsl = widget.highlightUsl ?? UslArea.centro;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.84,
      maxChildSize: 0.94,
      minChildSize: 0.45,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Semantics(
              header: true,
              child: Text(
                s.howToSwitchTitle,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              s.howToSwitchSubtitle,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppTheme.textSecondary,
              ),
            ),
            if (widget.highlightUsl != null) ...[
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.account_balance_outlined,
                      size: 16,
                      color: AppTheme.primaryTeal,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.clinicBelongsToUsl(widget.highlightUsl!.label),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.primaryTeal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              s.guideSelectUslLabel,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final u in UslArea.values)
                  ChoiceChip(
                    label: Text(u.label),
                    selected: _selectedUsl == u,
                    onSelected: (_) => setState(() => _selectedUsl = u),
                    selectedColor: AppTheme.primaryLight,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: _selectedUsl == u
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: _selectedUsl == u
                          ? AppTheme.primaryTeal
                          : AppTheme.textPrimary,
                    ),
                    side: BorderSide(
                      color: _selectedUsl == u
                          ? AppTheme.primaryTeal
                          : const Color(0xFFCBD5E1),
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _StepGuideCard(
              icon: Icons.bolt_rounded,
              accent: AppTheme.availableGreen,
              accentBg: AppTheme.availableBg,
              title: s.guideStandardTitle,
              steps: s.guideStandardSteps,
              actionLabel: s.openCambioMedico,
              onAction: ExternalActions.openCambioMedico,
              primaryAction: true,
            ),
            const SizedBox(height: 12),
            _StepGuideCard(
              icon: Icons.swap_horiz_rounded,
              accent: AppTheme.primaryTeal,
              accentBg: AppTheme.primaryLight,
              title: s.guideOutOfAreaTitle,
              callout: s.guideOutOfAreaWarning,
              steps: s.guideOutOfAreaSteps(_selectedUsl),
              actionLabel: s.guideDerogaLinkLabel(_selectedUsl.label),
              onAction: () => ExternalActions.openExternalUri(
                ExternalActions.uslDerogaUri(_selectedUsl),
              ),
            ),
            const SizedBox(height: 12),
            _StepGuideCard(
              icon: Icons.family_restroom_rounded,
              accent: AppTheme.plsBlue,
              accentBg: AppTheme.plsBg,
              title: s.guideFamilyTitle,
              callout: s.guideFamilyWarning,
              steps: s.guideFamilySteps,
              actionLabel: s.guideAnagrafeLinkLabel(_selectedUsl.label),
              onAction: () => ExternalActions.openExternalUri(
                ExternalActions.uslAnagrafeUri(_selectedUsl),
              ),
            ),
            const SizedBox(height: 12),
            _StepGuideCard(
              icon: Icons.school_outlined,
              accent: AppTheme.lowAmber,
              accentBg: AppTheme.lowBg,
              title: s.guideTemporaryTitle,
              callout: s.guideTemporaryWarning,
              steps: s.guideTemporarySteps,
              actionLabel: s.guideDomicilioLinkLabel(_selectedUsl.label),
              onAction: () => ExternalActions.openExternalUri(
                ExternalActions.uslDomicilioUri(_selectedUsl),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.lowBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.lowAmber.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: AppTheme.lowAmber,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      s.guideFormsHeadsUp,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textPrimary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.guideWhereToGoTitle,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.guideWhereToGoBody,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final u in UslArea.values)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            backgroundColor: _selectedUsl == u
                                ? AppTheme.primaryLight
                                : Colors.white,
                            side: BorderSide(
                              color: _selectedUsl == u
                                  ? AppTheme.primaryTeal
                                  : const Color(0xFFCBD5E1),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () => ExternalActions.openUslPortal(u),
                          icon: const Icon(Icons.open_in_new_rounded, size: 15),
                          label: Text(
                            u.label,
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StepGuideCard extends StatelessWidget {
  const _StepGuideCard({
    required this.icon,
    required this.accent,
    required this.accentBg,
    required this.title,
    required this.steps,
    required this.actionLabel,
    required this.onAction,
    this.callout,
    this.primaryAction = false,
  });

  final IconData icon;
  final Color accent;
  final Color accentBg;
  final String title;
  final String? callout;
  final List<String> steps;
  final String actionLabel;
  final VoidCallback onAction;
  final bool primaryAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accentBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (callout != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: accentBg.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                callout!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: accent,
                  height: 1.35,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          for (var i = 0; i < steps.length; i++) ...[
            Padding(
              padding: EdgeInsets.only(bottom: i < steps.length - 1 ? 8 : 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    margin: const EdgeInsets.only(top: 1),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      steps[i],
                      style: const TextStyle(
                        fontSize: 12.8,
                        color: Color(0xFF334155),
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 11),
          SizedBox(
            width: double.infinity,
            child: primaryAction
                ? FilledButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: Text(actionLabel),
                  )
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: accent,
                      side: BorderSide(color: accent.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onPressed: onAction,
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: Text(
                      actionLabel,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
