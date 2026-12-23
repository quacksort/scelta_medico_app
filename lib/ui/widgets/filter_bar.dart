import 'package:flutter/material.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/ui/theme.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.filter,
    required this.hasUserLocation,
    required this.comuni,
    required this.onUpdateFilter,
    required this.onSetRadius,
    required this.onResetFilters,
  });

  final SearchFilter filter;
  final bool hasUserLocation;
  final List<String> comuni;
  final ValueChanged<SearchFilter> onUpdateFilter;
  final ValueChanged<double?> onSetRadius;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    final radiusLabel = filter.radiusKm != null
        ? 'Entro ${_fmtKm(filter.radiusKm!)} km'
        : 'Raggio: tutti';

    final advCount = filter.activeAdvancedFilterCount +
        (filter.query.trim().isNotEmpty ? 1 : 0);

    return Semantics(
      container: true,
      label: 'Filtri di ricerca medici',
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            Semantics(
              label: 'Medici di Medicina Generale',
              toggled: filter.includeMmg,
              child: FilterChip(
                label: const Text('MMG'),
                tooltip: 'Medici di Medicina Generale (medici di famiglia)',
                selected: filter.includeMmg,
                showCheckmark: false,
                selectedColor: AppTheme.primaryLight,
                avatar: Icon(
                  Icons.medical_services_outlined,
                  size: 16,
                  color: filter.includeMmg
                      ? AppTheme.primaryTeal
                      : AppTheme.textSecondary,
                ),
                onSelected: (v) =>
                    onUpdateFilter(filter.copyWith(includeMmg: v)),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              label: 'Pediatri di Libera Scelta',
              toggled: filter.includePls,
              child: FilterChip(
                label: const Text('Pediatri'),
                tooltip: 'Pediatri di Libera Scelta',
                selected: filter.includePls,
                showCheckmark: false,
                selectedColor: AppTheme.plsBg,
                avatar: Icon(
                  Icons.child_care_outlined,
                  size: 16,
                  color: filter.includePls
                      ? AppTheme.plsBlue
                      : AppTheme.textSecondary,
                ),
                onSelected: (v) =>
                    onUpdateFilter(filter.copyWith(includePls: v)),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              label: 'Mostra solo medici con posti disponibili',
              toggled: filter.onlyAvailable,
              child: FilterChip(
                label: const Text('Solo disponibili'),
                tooltip: 'Mostra solo medici con posti liberi',
                selected: filter.onlyAvailable,
                showCheckmark: false,
                selectedColor: AppTheme.availableBg,
                avatar: Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: filter.onlyAvailable
                      ? AppTheme.availableGreen
                      : AppTheme.textSecondary,
                ),
                onSelected: (v) =>
                    onUpdateFilter(filter.copyWith(onlyAvailable: v)),
              ),
            ),
            const SizedBox(width: 8),
            ActionChip(
              label: Text(radiusLabel),
              tooltip: 'Imposta la distanza massima in chilometri',
              backgroundColor: (hasUserLocation && filter.radiusKm != null)
                  ? AppTheme.primaryLight
                  : Colors.white,
              avatar: Icon(
                Icons.radar_rounded,
                size: 16,
                color: (hasUserLocation && filter.radiusKm != null)
                    ? AppTheme.primaryTeal
                    : AppTheme.textSecondary,
              ),
              onPressed: () => _openRadiusDialog(context),
            ),
            const SizedBox(width: 8),
            ActionChip(
              label: Text(advCount > 0 ? 'Filtri ($advCount)' : 'Filtri'),
              tooltip: 'Apri filtri avanzati: USL, comune, nome medico e orari',
              backgroundColor:
                  advCount > 0 ? AppTheme.primaryLight : Colors.white,
              avatar: Icon(
                Icons.tune_rounded,
                size: 16,
                color: advCount > 0
                    ? AppTheme.primaryTeal
                    : AppTheme.textSecondary,
              ),
              onPressed: () => _openAdvancedFiltersSheet(context),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmtKm(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

  Future<void> _openRadiusDialog(BuildContext context) async {
    final controller = TextEditingController(
      text: filter.radiusKm != null ? _fmtKm(filter.radiusKm!) : '',
    );
    const presets = <double>[1, 2, 5, 10, 20];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 4,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: const Text(
                  'Mostra ambulatori entro N km',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                hasUserLocation
                    ? 'Filtra gli ambulatori in linea d\'aria rispetto al tuo indirizzo.'
                    : 'Imposta un raggio ora: verrà applicato appena inserisci il tuo indirizzo o attivi il GPS.',
                style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final km in presets)
                    ChoiceChip(
                      label: Text('${_fmtKm(km)} km'),
                      selected: filter.radiusKm == km,
                      selectedColor: AppTheme.primaryLight,
                      onSelected: (_) {
                        onSetRadius(km);
                        Navigator.pop(ctx);
                      },
                    ),
                  ChoiceChip(
                    label: const Text('Nessun limite'),
                    selected: filter.radiusKm == null,
                    selectedColor: AppTheme.primaryLight,
                    onSelected: (_) {
                      onSetRadius(null);
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Distanza personalizzata (km)',
                        hintText: 'es. 3.5',
                        suffixText: 'km',
                      ),
                      onSubmitted: (val) {
                        final parsed =
                            double.tryParse(val.trim().replaceAll(',', '.'));
                        onSetRadius(
                            parsed != null && parsed > 0 ? parsed : null);
                        Navigator.pop(ctx);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: () {
                      final parsed = double.tryParse(
                          controller.text.trim().replaceAll(',', '.'));
                      onSetRadius(
                          parsed != null && parsed > 0 ? parsed : null);
                      Navigator.pop(ctx);
                    },
                    child: const Text('Applica'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openAdvancedFiltersSheet(BuildContext context) async {
    var draft = filter;
    final queryCtrl = TextEditingController(text: filter.query);

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              maxChildSize: 0.92,
              minChildSize: 0.45,
              builder: (ctx, scrollCtrl) {
                return ListView(
                  controller: scrollCtrl,
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                  ),
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Semantics(
                          header: true,
                          child: const Text(
                            'Filtri avanzati',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            onResetFilters();
                            Navigator.pop(ctx);
                          },
                          child: const Text('Ripristina'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: queryCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Cerca medico, ambito, AFT o via',
                        prefixIcon: Icon(Icons.person_search_rounded),
                      ),
                      onChanged: (v) =>
                          setSheetState(() => draft = draft.copyWith(query: v)),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Azienda USL',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Tutta la Toscana'),
                          selected: draft.usl == null,
                          selectedColor: AppTheme.primaryLight,
                          onSelected: (_) => setSheetState(
                            () => draft = draft.copyWith(clearUsl: true),
                          ),
                        ),
                        for (final u in UslArea.values)
                          ChoiceChip(
                            label: Text(u.label),
                            selected: draft.usl == u,
                            selectedColor: AppTheme.primaryLight,
                            onSelected: (_) => setSheetState(
                              () => draft = draft.copyWith(usl: u),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Comune',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          comuni.contains(draft.comune) ? draft.comune : null,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        hintText: 'Tutti i comuni',
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Tutti i comuni'),
                        ),
                        for (final c in comuni)
                          DropdownMenuItem<String?>(
                            value: c,
                            child: Text(c),
                          ),
                      ],
                      onChanged: (val) => setSheetState(() {
                        draft = val == null
                            ? draft.copyWith(clearComune: true)
                            : draft.copyWith(comune: val);
                      }),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Orari di ricevimento',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: const Text('Tutti i giorni'),
                          selected: draft.weekday == null,
                          selectedColor: AppTheme.primaryLight,
                          onSelected: (_) => setSheetState(
                            () => draft = draft.copyWith(clearWeekday: true),
                          ),
                        ),
                        for (final day in Weekday.values.take(6))
                          ChoiceChip(
                            label: Text(day.shortLabel),
                            selected: draft.weekday == day,
                            selectedColor: AppTheme.primaryLight,
                            onSelected: (_) => setSheetState(
                              () => draft = draft.copyWith(weekday: day),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in TimeSlotPeriod.values)
                          ChoiceChip(
                            label: Text(p.label),
                            selected: draft.timePeriod == p,
                            selectedColor: AppTheme.primaryLight,
                            onSelected: (_) => setSheetState(
                              () => draft = draft.copyWith(timePeriod: p),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Solo accesso libero (senza appuntamento)'),
                      value: draft.onlyWalkIn,
                      onChanged: (v) => setSheetState(
                        () => draft = draft.copyWith(onlyWalkIn: v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: () {
                          onUpdateFilter(draft);
                          Navigator.pop(ctx);
                        },
                        child: const Text('Applica filtri'),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}
