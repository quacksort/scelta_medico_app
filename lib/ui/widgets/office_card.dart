import 'package:flutter/material.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';

class OfficeCard extends StatelessWidget {
  const OfficeCard({
    super.key,
    required this.entry,
    required this.onTap,
    this.isSelected = false,
  });

  final OfficeEntry entry;
  final VoidCallback onTap;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final m = entry.medico;
    final a = entry.ambulatorio;
    final phone = a.telefono ?? a.segreteria ?? m.cellulare;
    final dialable = ExternalActions.extractDialablePhone(phone);

    return Semantics(
      container: true,
      selected: isSelected,
      label:
          '${m.displayTitle}, ${s.doctorTypeLabel(m.tipologia)}, '
          '${s.availabilityTier(m.scelteDisponibili)}, '
          '${a.fullAddress}'
          '${entry.distanceKm != null ? ", ${ExternalActions.formatDistance(entry.distanceKm, lang: s.lang)}" : ""}',
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isSelected ? AppTheme.selectedPin : const Color(0xFFCBD5E1),
            width: isSelected ? 2.0 : 1.0,
          ),
        ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            _TypeBadge(type: m.tipologia),
                            const SizedBox(width: 6),
                            _AvailabilityBadge(slots: m.scelteDisponibili),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          m.displayTitle,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (entry.distanceKm != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.near_me_rounded,
                            size: 14,
                            color: AppTheme.primaryTeal,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            ExternalActions.formatDistance(
                              entry.distanceKm,
                              lang: s.lang,
                            ),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryTeal,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.place_outlined,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          a.fullAddress,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: Color(0xFF334155),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        if (a.extraAddressNote != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            a.extraAddressNote!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.textSecondary,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (a.geoPrecision == GeoPrecision.comune) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 13,
                      color: AppTheme.lowAmber,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        s.approxLocationWarning,
                        style: const TextStyle(
                            fontSize: 11.5, color: AppTheme.lowAmber),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.schedule_rounded,
                      size: 15,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      ExternalActions.summarizeSchedule(a, strings: s),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Semantics(
                    button: true,
                    label: '${s.openInGoogleMaps}: ${m.displayTitle}',
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => ExternalActions.openGoogleMaps(
                        lat: a.lat,
                        lon: a.lon,
                        address: a.fullAddress,
                      ),
                      icon: const Icon(Icons.directions_rounded, size: 16),
                      label: Text(s.mapsButton,
                          style: const TextStyle(fontSize: 12.5)),
                    ),
                  ),
                  if (dialable != null)
                    Semantics(
                      button: true,
                      label: '${s.callButton} ${m.displayTitle} $dialable',
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => ExternalActions.callPhone(phone!),
                        icon: const Icon(Icons.call_outlined, size: 16),
                        label: Text(s.callButton,
                            style: const TextStyle(fontSize: 12.5)),
                      ),
                    ),
                  Semantics(
                    button: true,
                    label: '${s.detailsButton}: ${m.displayTitle}',
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: onTap,
                      child: Text(s.detailsButton),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.type});
  final DoctorType type;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final isPls = type == DoctorType.pls;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isPls ? AppTheme.plsBg : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        s.doctorTypeShort(type),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: isPls ? AppTheme.plsBlue : const Color(0xFF334155),
        ),
      ),
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  const _AvailabilityBadge({required this.slots});
  final int slots;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final Color fg;
    final Color bg;
    final String label;

    if (slots <= 0) {
      fg = AppTheme.fullSlate;
      bg = AppTheme.fullBg;
      label = s.fullStatus;
    } else if (slots < AppStrings.lowSlotsThreshold) {
      fg = AppTheme.lowAmber;
      bg = AppTheme.lowBg;
      label = s.limitedSlotsStatus;
    } else {
      fg = AppTheme.availableGreen;
      bg = AppTheme.availableBg;
      label = s.availableStatus;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}
