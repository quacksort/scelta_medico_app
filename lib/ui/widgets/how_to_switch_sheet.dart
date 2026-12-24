import 'package:flutter/material.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';

class HowToSwitchSheet extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.80,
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
            if (highlightUsl != null) ...[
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
                        s.clinicBelongsToUsl(highlightUsl!.label),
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
            const SizedBox(height: 14),
            _GuideCard(
              icon: Icons.bolt_rounded,
              accent: AppTheme.availableGreen,
              accentBg: AppTheme.availableBg,
              title: s.guideStandardTitle,
              body: s.guideStandardBody,
            ),
            const SizedBox(height: 10),
            _GuideCard(
              icon: Icons.swap_horiz_rounded,
              accent: AppTheme.primaryTeal,
              accentBg: AppTheme.primaryLight,
              title: s.guideOutOfAreaTitle,
              body: s.guideOutOfAreaBody,
            ),
            const SizedBox(height: 10),
            _GuideCard(
              icon: Icons.family_restroom_rounded,
              accent: AppTheme.plsBlue,
              accentBg: AppTheme.plsBg,
              title: s.guideFamilyTitle,
              body: s.guideFamilyBody,
            ),
            const SizedBox(height: 10),
            _GuideCard(
              icon: Icons.school_outlined,
              accent: AppTheme.lowAmber,
              accentBg: AppTheme.lowBg,
              title: s.guideTemporaryTitle,
              body: s.guideTemporaryBody,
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
                            backgroundColor: highlightUsl == u
                                ? AppTheme.primaryLight
                                : Colors.white,
                            side: BorderSide(
                              color: highlightUsl == u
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
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: ExternalActions.openCambioMedico,
                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                label: Text(s.openCambioMedico),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _GuideCard extends StatelessWidget {
  const _GuideCard({
    required this.icon,
    required this.accent,
    required this.accentBg,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color accent;
  final Color accentBg;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppTheme.surfaceBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12.8,
                    color: Color(0xFF334155),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
