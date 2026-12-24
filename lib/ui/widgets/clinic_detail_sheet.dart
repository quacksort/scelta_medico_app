import 'package:flutter/material.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';
import 'package:scelta_medico_app/ui/widgets/how_to_switch_sheet.dart';

class ClinicDetailSheet extends StatelessWidget {
  const ClinicDetailSheet({
    super.key,
    required this.clinic,
    this.dataUpdatedAt,
  });

  final ClinicGroup clinic;
  final DateTime? dataUpdatedAt;

  static Future<void> show(
    BuildContext context,
    ClinicGroup clinic, {
    DateTime? dataUpdatedAt,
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
        child: ClinicDetailSheet(
          clinic: clinic,
          dataUpdatedAt: dataUpdatedAt,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final fullAddress = '${clinic.ubicazione}, ${clinic.comune}';

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: clinic.entries.length > 1 ? 0.72 : 0.62,
      maxChildSize: 0.92,
      minChildSize: 0.35,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          clinic.ubicazione,
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          clinic.comune,
                          style: const TextStyle(
                            fontSize: 14,
                            color: AppTheme.textSecondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (clinic.noteIndirizzo != null &&
                            clinic.noteIndirizzo!.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(
                                Icons.notes_rounded,
                                size: 14,
                                color: AppTheme.primaryTeal,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  clinic.noteIndirizzo!,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppTheme.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (clinic.distanceKm != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ExternalActions.formatDistance(
                        clinic.distanceKm,
                        lang: s.lang,
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryTeal,
                      ),
                    ),
                  ),
              ],
            ),
            if (clinic.geoPrecision == GeoPrecision.comune) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.lowBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded,
                        size: 16, color: AppTheme.lowAmber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.approxLocationDetail,
                        style: const TextStyle(
                            fontSize: 12.5, color: AppTheme.lowAmber),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ExternalActions.openGoogleMaps(
                      lat: clinic.point.latitude,
                      lon: clinic.point.longitude,
                      address: fullAddress,
                    ),
                    icon: const Icon(Icons.directions_rounded, size: 18),
                    label: Text(s.openInGoogleMaps),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: ExternalActions.openCambioMedico,
                    icon: const Icon(Icons.open_in_new_rounded, size: 18),
                    label: Text(s.cambioMedicoShort),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  backgroundColor: AppTheme.primaryLight.withValues(alpha: 0.55),
                  foregroundColor: AppTheme.primaryTeal,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  final usl = clinic.entries.isNotEmpty
                      ? clinic.entries.first.medico.usl
                      : null;
                  HowToSwitchSheet.show(context, highlightUsl: usl);
                },
                icon: const Icon(Icons.help_outline_rounded, size: 17),
                label: Text(
                  s.howToSwitchDetailLink,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                s.doctorsInClinicHeader(clinic.entries.length),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (dataUpdatedAt != null) ...[
                          Text(
                            s.dataUpdatedAt(
                              ExternalActions.formatDateIt(dataUpdatedAt),
                            ),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                        ],
                        Text(
                          s.indicativeAvailabilityNote,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final entry in clinic.entries) ...[
              _DoctorDetailBlock(
                entry: entry,
                dataUpdatedAt: dataUpdatedAt,
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 4),
            Center(
              child: TextButton.icon(
                onPressed: () {
                  final doctorsSummary = clinic.entries
                      .map((e) {
                        final phones = [
                          if (e.ambulatorio.telefono != null)
                            'Studio: ${e.ambulatorio.telefono}',
                          if (e.ambulatorio.segreteria != null &&
                              e.ambulatorio.segreteria != e.ambulatorio.telefono)
                            'Segreteria: ${e.ambulatorio.segreteria}',
                        ].join(' | ');
                        return '- ${e.medico.displayTitle}'
                            '${phones.isNotEmpty ? " ($phones)" : ""}';
                      })
                      .join('\n');
                  ExternalActions.openBugReport(
                    title: 'Errore dati: ${clinic.ubicazione}, ${clinic.comune}',
                    body: '### Ambulatorio segnalato\n'
                        '- **Indirizzo mostrato:** ${clinic.ubicazione}, ${clinic.comune}\n'
                        '- **Coordinate:** ${clinic.point.latitude.toStringAsFixed(6)}, ${clinic.point.longitude.toStringAsFixed(6)}\n'
                        '- **Medici:**\n$doctorsSummary\n\n'
                        '### Cosa non è corretto?\n'
                        '(es. indirizzo sbagliato, pin nel posto sbagliato, numero di telefono errato o orari cambiati)\n',
                  );
                },
                icon: const Icon(Icons.flag_outlined, size: 17),
                label: Text(s.reportDataError),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DoctorDetailBlock extends StatelessWidget {
  const _DoctorDetailBlock({
    required this.entry,
    this.dataUpdatedAt,
  });

  final OfficeEntry entry;
  final DateTime? dataUpdatedAt;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final m = entry.medico;
    final a = entry.ambulatorio;
    final isLow =
        m.isAvailable && m.scelteDisponibili < AppStrings.lowSlotsThreshold;
    final badgeBg = !m.isAvailable
        ? AppTheme.fullBg
        : (isLow ? AppTheme.lowBg : AppTheme.availableBg);
    final badgeFg = !m.isAvailable
        ? AppTheme.fullSlate
        : (isLow ? AppTheme.lowAmber : AppTheme.availableGreen);
    final updatedTooltip = dataUpdatedAt != null
        ? '${s.dataUpdatedAt(ExternalActions.formatDateIt(dataUpdatedAt))}\n${s.indicativeAvailabilityNote}'
        : s.indicativeAvailabilityNote;

    final byDay = <Weekday, List<FasciaOraria>>{};
    for (final f in a.fasce) {
      byDay.putIfAbsent(f.giorno, () => []).add(f);
    }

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
            children: [
              Expanded(
                child: Text(
                  m.displayTitle,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Tooltip(
                message: updatedTooltip,
                triggerMode: TooltipTriggerMode.tap,
                showDuration: const Duration(seconds: 5),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        m.isAvailable
                            ? s.openSlotsCount(m.scelteDisponibili)
                            : s.fullStatus,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: badgeFg,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.info_outline_rounded,
                        size: 13.5,
                        color: badgeFg.withValues(alpha: 0.85),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              _InfoChip(
                icon: Icons.badge_outlined,
                text: s.doctorTypeLabel(m.tipologia),
              ),
              _InfoChip(
                icon: Icons.account_balance_outlined,
                text: m.usl.label,
              ),
              if (m.ambito.isNotEmpty)
                _InfoChip(
                  icon: Icons.map_outlined,
                  text: s.ambitoChip(m.ambito),
                ),
              if (m.aft != null && m.aft!.isNotEmpty)
                _InfoChip(
                  icon: Icons.groups_outlined,
                  text: 'AFT: ${m.aft!}',
                ),
              if (a.principale)
                _InfoChip(
                  icon: Icons.star_outline_rounded,
                  text: s.mainClinic,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            s.hoursLabel,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          if (byDay.isNotEmpty)
            Column(
              children: [
                for (final day in Weekday.values)
                  if (byDay[day] != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 86,
                            child: Text(
                              s.weekdayFull(day),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final slot in byDay[day]!)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFFCBD5E1),
                                      ),
                                    ),
                                    child: Text(
                                      '${slot.start}–${slot.end}${slot.appuntamento ? s.byAppointmentTag : s.walkInTag}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Color(0xFF1E293B),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            )
          else
            Text(
              a.orarioRaw.isEmpty ? s.hoursNotProvided : a.orarioRaw,
              style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
            ),
          if (a.telefono != null ||
              a.segreteria != null ||
              m.cellulare != null) ...[
            const SizedBox(height: 12),
            Text(
              s.contactsHeader,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _buildPhoneChips(
                strings: s,
                telefono: a.telefono,
                segreteria: a.segreteria,
                cellulare: m.cellulare,
              ),
            ),
          ],
          if (m.noteContatti.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final note in m.noteContatti)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '• $note',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ),
          ],
          if (m.codiceRegionale.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              s.regionalCode(m.codiceRegionale),
              style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
          ),
        ),
      ],
    );
  }
}

List<Widget> _buildPhoneChips({
  required AppStrings strings,
  required String? telefono,
  required String? segreteria,
  required String? cellulare,
}) {
  final chips = <Widget>[];
  final seen = <String>{};

  void addGroup(String label, String? raw) {
    if (raw == null || raw.trim().isEmpty) return;
    for (final item in ExternalActions.splitDisplayPhones(raw)) {
      final key = item.trim();
      if (key.isEmpty || !seen.add(key)) continue;
      chips.add(_PhoneChip(label: label, raw: key));
    }
  }

  final t = telefono?.trim() ?? '';
  final s = segreteria?.trim() ?? '';
  if (t.isNotEmpty && s.isNotEmpty && t == s) {
    addGroup(strings.studioAndDeskLabel, t);
  } else {
    addGroup(strings.studioLabel, t);
    addGroup(strings.segreteriaLabel, s);
  }
  addGroup(strings.contactabilityLabel, cellulare);
  return chips;
}

class _PhoneChip extends StatelessWidget {
  const _PhoneChip({required this.label, required this.raw});
  final String label;
  final String raw;

  @override
  Widget build(BuildContext context) {
    final dialable = ExternalActions.extractDialablePhone(raw);
    return ActionChip(
      avatar: const Icon(Icons.call_rounded, size: 16, color: AppTheme.primaryTeal),
      backgroundColor: Colors.white,
      label: Text(
        '$label: $raw',
        style: const TextStyle(fontSize: 12.5),
      ),
      onPressed: dialable == null ? null : () => ExternalActions.callPhone(raw),
    );
  }
}
