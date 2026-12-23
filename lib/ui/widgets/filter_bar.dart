import 'package:flutter/material.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/ui/theme.dart';

class FilterBar extends StatelessWidget {
  const FilterBar({
    super.key,
    required this.filter,
    required this.hasUserLocation,
    required this.comuni,
    required this.allMedici,
    required this.onUpdateFilter,
    required this.onSetRadius,
    required this.onResetFilters,
    this.wrap = false,
  });

  final SearchFilter filter;
  final bool hasUserLocation;
  final List<String> comuni;
  final List<Medico> allMedici;
  final ValueChanged<SearchFilter> onUpdateFilter;
  final ValueChanged<double?> onSetRadius;
  final VoidCallback onResetFilters;
  final bool wrap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final radiusLabel = s.radiusChipLabel(
      filter.radiusKm != null ? _fmtKm(filter.radiusKm!) : null,
    );

    final selectedDocCount = filter.selectedDoctorIds.length;
    final advCount = filter.activeAdvancedFilterCount +
        (filter.query.trim().isNotEmpty ? 1 : 0);

    final chips = <Widget>[
      Semantics(
        label: s.mmgTooltip,
        toggled: filter.includeMmg,
        child: FilterChip(
          label: Text(s.mmgShort),
          tooltip: s.mmgTooltip,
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
          onSelected: (v) => onUpdateFilter(filter.copyWith(includeMmg: v)),
        ),
      ),
      Semantics(
        label: s.pediatriTooltip,
        toggled: filter.includePls,
        child: FilterChip(
          label: Text(s.pediatriShort),
          tooltip: s.pediatriTooltip,
          selected: filter.includePls,
          showCheckmark: false,
          selectedColor: AppTheme.plsBg,
          avatar: Icon(
            Icons.child_care_outlined,
            size: 16,
            color:
                filter.includePls ? AppTheme.plsBlue : AppTheme.textSecondary,
          ),
          onSelected: (v) => onUpdateFilter(filter.copyWith(includePls: v)),
        ),
      ),
      Semantics(
        label: s.onlyAvailableSemantic,
        toggled: filter.onlyAvailable,
        child: FilterChip(
          label: Text(s.onlyAvailable),
          tooltip: s.onlyAvailableTooltip,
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
      ActionChip(
        label: Text(radiusLabel),
        tooltip: s.radiusTooltip,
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
      ActionChip(
        label: Text(s.uslChipLabel(filter.usl)),
        tooltip: s.uslPickerTooltip,
        backgroundColor:
            filter.usl != null ? AppTheme.primaryLight : Colors.white,
        avatar: Icon(
          Icons.account_balance_outlined,
          size: 16,
          color: filter.usl != null
              ? AppTheme.primaryTeal
              : AppTheme.textSecondary,
        ),
        onPressed: () => _openUslPickerSheet(context),
      ),
      ActionChip(
        label: Text(s.doctorsChipLabel(selectedDocCount)),
        tooltip: s.doctorsTooltip,
        backgroundColor:
            selectedDocCount > 0 ? AppTheme.primaryLight : Colors.white,
        avatar: Icon(
          Icons.people_outline_rounded,
          size: 16,
          color: selectedDocCount > 0
              ? AppTheme.primaryTeal
              : AppTheme.textSecondary,
        ),
        onPressed: () => _openDoctorPickerSheet(context),
      ),
      ActionChip(
        label: Text(s.filtersChipLabel(advCount)),
        tooltip: s.filtersTooltip,
        backgroundColor: advCount > 0 ? AppTheme.primaryLight : Colors.white,
        avatar: Icon(
          Icons.tune_rounded,
          size: 16,
          color: advCount > 0 ? AppTheme.primaryTeal : AppTheme.textSecondary,
        ),
        onPressed: () => _openAdvancedFiltersSheet(context),
      ),
    ];

    return Semantics(
      container: true,
      label: s.filtersSemantic,
      child: wrap
          ? SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: chips,
              ),
            )
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (var i = 0; i < chips.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    chips[i],
                  ],
                ],
              ),
            ),
    );
  }

  Future<void> _openUslPickerSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final s = AppStrings.of(ctx);
        const uslColors = {
          UslArea.centro: Color(0xFF0F766E),
          UslArea.nordOvest: Color(0xFF2563EB),
          UslArea.sudEst: Color(0xFFD97706),
        };
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  s.uslModalTitle,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.public_rounded,
                  color: AppTheme.textSecondary,
                ),
                title: Text(
                  s.allTuscany,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: filter.usl == null
                    ? const Icon(Icons.check_rounded,
                        color: AppTheme.primaryTeal)
                    : null,
                onTap: () {
                  onUpdateFilter(filter.copyWith(clearUsl: true));
                  Navigator.pop(ctx);
                },
              ),
              for (final u in UslArea.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: uslColors[u]!.withValues(alpha: 0.25),
                      shape: BoxShape.circle,
                      border: Border.all(color: uslColors[u]!, width: 2),
                    ),
                  ),
                  title: Text(
                    u.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.uslProvincesDesc(u),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  trailing: filter.usl == u
                      ? const Icon(Icons.check_rounded,
                          color: AppTheme.primaryTeal)
                      : null,
                  onTap: () {
                    onUpdateFilter(filter.copyWith(usl: u));
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openDoctorPickerSheet(BuildContext context) async {
    final selected = Set<String>.from(filter.selectedDoctorIds);
    var searchQuery = '';
    var showOnlySelected = false;
    final sortedBase = List<Medico>.from(allMedici)
      ..sort((a, b) => a.fullName.compareTo(b.fullName));

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final s = AppStrings.of(ctx);
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final tokens = searchQuery
                .trim()
                .toLowerCase()
                .split(RegExp(r'\s+'))
                .where((t) => t.isNotEmpty)
                .toList();

            // Keep stable alphabetical order so toggling a checkbox never jumps rows
            final visible = sortedBase.where((m) {
              if (showOnlySelected && !selected.contains(m.id)) return false;
              if (tokens.isEmpty) return true;
              final comuniStr = m.ambulatori.map((a) => a.comune).join(' ');
              final haystack =
                  '${m.cognome} ${m.nome} ${m.ambito} $comuniStr'.toLowerCase();
              return tokens.every(haystack.contains);
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.78,
              maxChildSize: 0.92,
              minChildSize: 0.45,
              builder: (ctx, scrollCtrl) {
                return Padding(
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Semantics(
                              header: true,
                              child: Text(
                                s.doctorPickerTitle(selected.length),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          if (selected.isNotEmpty)
                            TextButton(
                              onPressed: () => setSheetState(() {
                                selected.clear();
                                showOnlySelected = false;
                              }),
                              child: Text(s.clearSelection),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: InputDecoration(
                          hintText: s.searchDoctorHint,
                          prefixIcon: const Icon(Icons.person_search_rounded),
                        ),
                        onChanged: (v) =>
                            setSheetState(() => searchQuery = v),
                      ),
                      if (selected.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        FilterChip(
                          label: Text(s.onlySelectedCount(selected.length)),
                          selected: showOnlySelected,
                          selectedColor: AppTheme.primaryLight,
                          onSelected: (v) =>
                              setSheetState(() => showOnlySelected = v),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Expanded(
                        child: visible.isEmpty
                            ? Center(
                                child: Text(
                                  s.noDoctorFound,
                                  style: const TextStyle(
                                      color: AppTheme.textSecondary),
                                ),
                              )
                            : ListView.builder(
                                controller: scrollCtrl,
                                itemCount: visible.length,
                                itemBuilder: (context, index) {
                                  final m = visible[index];
                                  final isChecked = selected.contains(m.id);
                                  final comuniLabel = m.ambulatori
                                      .map((a) => a.comune)
                                      .toSet()
                                      .take(2)
                                      .join(', ');
                                  return CheckboxListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    value: isChecked,
                                    title: Text(
                                      m.displayTitle,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${s.doctorTypeShort(m.tipologia)} · $comuniLabel · '
                                      '${m.isAvailable ? s.slotsCount(m.scelteDisponibili) : s.fullStatus}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    onChanged: (checked) {
                                      setSheetState(() {
                                        if (checked == true) {
                                          selected.add(m.id);
                                        } else {
                                          selected.remove(m.id);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: () {
                            // If user explicitly picked specific doctors, ensure their types & availability can be seen
                            var next = filter.copyWith(
                              selectedDoctorIds: Set<String>.from(selected),
                            );
                            if (selected.isNotEmpty) {
                              final picked = allMedici
                                  .where((m) => selected.contains(m.id))
                                  .toList();
                              if (picked
                                  .any((m) => m.tipologia == DoctorType.pls)) {
                                next = next.copyWith(includePls: true);
                              }
                              if (picked
                                  .any((m) => m.tipologia == DoctorType.mmg)) {
                                next = next.copyWith(includeMmg: true);
                              }
                              if (picked.any((m) => !m.isAvailable)) {
                                next = next.copyWith(onlyAvailable: false);
                              }
                            }
                            onUpdateFilter(next);
                            Navigator.pop(ctx);
                          },
                          child: Text(s.showDoctorsAction(selected.length)),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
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
        final s = AppStrings.of(ctx);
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
                child: Text(
                  s.radiusModalTitle,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                s.radiusModalSubtitle(hasUserLocation),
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
                    label: Text(s.noLimit),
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
                      decoration: InputDecoration(
                        labelText: s.customDistanceLabel,
                        hintText: s.customDistanceHint,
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
                    child: Text(s.apply),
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
        final s = AppStrings.of(ctx);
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
                          child: Text(
                            s.advancedFiltersTitle,
                            style: const TextStyle(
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
                          child: Text(s.reset),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: queryCtrl,
                      decoration: InputDecoration(
                        labelText: s.searchTextLabel,
                        prefixIcon: const Icon(Icons.person_search_rounded),
                      ),
                      onChanged: (v) =>
                          setSheetState(() => draft = draft.copyWith(query: v)),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      s.uslLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(s.allTuscany),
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
                    Text(
                      s.comuneLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          comuni.contains(draft.comune) ? draft.comune : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        hintText: s.allComuni,
                      ),
                      items: [
                        DropdownMenuItem<String?>(
                          value: null,
                          child: Text(s.allComuni),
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
                    Text(
                      s.hoursLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        ChoiceChip(
                          label: Text(s.allDays),
                          selected: draft.weekday == null,
                          selectedColor: AppTheme.primaryLight,
                          onSelected: (_) => setSheetState(
                            () => draft = draft.copyWith(clearWeekday: true),
                          ),
                        ),
                        for (final day in Weekday.values.take(6))
                          ChoiceChip(
                            label: Text(s.weekdayShort(day)),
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
                            label: Text(s.timePeriodLabel(p)),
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
                      title: Text(s.walkInOnly),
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
                        child: Text(s.applyFilters),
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
