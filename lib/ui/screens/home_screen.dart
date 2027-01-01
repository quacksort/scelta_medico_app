import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/cubit/medici_cubit.dart';
import 'package:scelta_medico_app/cubit/medici_state.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';
import 'package:scelta_medico_app/ui/utils/map_animator.dart';
import 'package:scelta_medico_app/ui/widgets/address_search_bar.dart';
import 'package:scelta_medico_app/ui/widgets/clinic_detail_sheet.dart';
import 'package:scelta_medico_app/ui/widgets/filter_bar.dart';
import 'package:scelta_medico_app/ui/widgets/how_to_switch_sheet.dart';
import 'package:scelta_medico_app/ui/widgets/medici_map.dart';
import 'package:scelta_medico_app/ui/widgets/office_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.geocodingService});

  final GeocodingService geocodingService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final SmoothMapMover _mapMover;
  final ValueNotifier<double> _mobileSheetExtent = ValueNotifier<double>(0.32);

  @override
  void initState() {
    super.initState();
    _mapMover = SmoothMapMover(vsync: this, mapController: _mapController);
  }

  @override
  void dispose() {
    _mobileSheetExtent.dispose();
    _mapMover.dispose();
    super.dispose();
  }

  void _onMapPinTapped(BuildContext context, ClinicGroup clinic) {
    final cubit = context.read<MediciCubit>();
    cubit.selectClinic(clinic);
    ClinicDetailSheet.show(
      context,
      clinic,
      dataUpdatedAt: cubit.state.dataset?.effectiveUpdatedAt,
    );
  }

  void _onMapLongPressed(BuildContext context, LatLng point) {
    final s = AppStrings.of(context);
    context.read<MediciCubit>().setCustomMapLocation(
          point.latitude,
          point.longitude,
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(s.mapPinUpdated),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _onOfficeCardTapped(
    BuildContext context,
    MediciState state,
    OfficeEntry entry,
  ) {
    final matchingClinic = state.filteredClinics.cast<ClinicGroup?>().firstWhere(
          (c) => c?.locationKey == entry.ambulatorio.locationKey,
          orElse: () => null,
        );
    if (matchingClinic != null) {
      context.read<MediciCubit>().selectClinic(matchingClinic);
      final currentZoom = _mapController.camera.zoom;
      _mapMover.animateTo(
        matchingClinic.point,
        currentZoom < 14.5 ? 15.0 : currentZoom,
      );
      ClinicDetailSheet.show(
        context,
        matchingClinic,
        dataUpdatedAt: state.dataset?.effectiveUpdatedAt,
      );
    } else if (entry.ambulatorio.point != null) {
      final synthetic = ClinicGroup(
        locationKey: entry.ambulatorio.locationKey,
        point: entry.ambulatorio.point!,
        comune: entry.ambulatorio.comune,
        ubicazione: entry.ambulatorio.displayAddress,
        noteIndirizzo: entry.ambulatorio.extraAddressNote,
        geoPrecision: entry.ambulatorio.geoPrecision,
        distanceKm: entry.distanceKm,
        entries: [entry],
      );
      ClinicDetailSheet.show(
        context,
        synthetic,
        dataUpdatedAt: state.dataset?.effectiveUpdatedAt,
      );
    }
  }

  void _showInfoDialog(BuildContext context, MediciState state) {
    final ds = state.dataset;
    final s = AppStrings.of(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => SelectionArea(
        child: AlertDialog(
          title: Text(s.appTitle),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.infoDescription),
                const SizedBox(height: 12),
                Text(
                  s.infoMeta(
                    updatedDate:
                        ExternalActions.formatDateIt(ds?.effectiveUpdatedAt),
                    lastDataChangeDate:
                        ExternalActions.formatDateIt(ds?.generatedAt),
                    doctorsCount: ds?.medici.length ?? 0,
                    clinicsCount: ds?.totalAmbulatori ?? 0,
                  ),
                  style: const TextStyle(
                      fontSize: 13, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                Text(
                  s.longPressTip,
                  style: const TextStyle(
                      fontSize: 12.5, color: Color(0xFF475569)),
                ),
                const SizedBox(height: 12),
                Text(
                  s.officialPortalNote,
                  style: const TextStyle(
                      fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                Text(
                  s.licensesAttribution,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 14),
                const Divider(height: 1),
                const SizedBox(height: 12),
                Text(
                  s.contactsAndReportsTitle,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  s.contactsAndReportsDesc,
                  style: const TextStyle(
                      fontSize: 12.5, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Email: ${ExternalActions.contactEmail}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => ExternalActions.openContactEmail(
                        subject: s.isEn
                            ? 'Tuscany Doctor Finder - Feedback / Error Report'
                            : 'Scelta Medico Toscana - Segnalazione',
                      ),
                      icon: const Icon(Icons.email_outlined, size: 17),
                      label: Text(s.emailContact),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => ExternalActions.openBugReport(
                        title: s.isEn
                            ? 'Bug / data error report'
                            : 'Segnalazione bug / errore dati',
                        body: s.isEn
                            ? '### Issue type\n'
                                '- [ ] Wrong address or pin\n'
                                '- [ ] Wrong phone number\n'
                                '- [ ] Website bug\n\n'
                                '### Details\n'
                            : '### Tipo di problema\n'
                                '- [ ] Indirizzo o pin errato\n'
                                '- [ ] Numero di telefono errato\n'
                                '- [ ] Bug del sito\n\n'
                                '### Dettagli\n',
                      ),
                      icon: const Icon(Icons.bug_report_outlined, size: 17),
                      label: Text(s.reportBugOrError),
                    ),
                    TextButton.icon(
                      onPressed: ExternalActions.openRepository,
                      icon: const Icon(Icons.code_rounded, size: 17),
                      label: Text(s.githubProject),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                HowToSwitchSheet.show(context);
              },
              icon: const Icon(Icons.help_outline_rounded, size: 17),
              label: Text(s.howToSwitchButton),
            ),
            TextButton(
              onPressed: ExternalActions.openCambioMedico,
              child: Text(s.openCambioMedico),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.close),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MediciCubit, MediciState>(
      listenWhen: (prev, curr) =>
          curr.locationError != null &&
          curr.locationError != prev.locationError,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(state.locationError!),
            behavior: SnackBarBehavior.floating,
          ),
        );
      },
      builder: (context, state) {
        final s = AppStrings.of(context);
        if (state.status == LoadStatus.loading ||
            state.status == LoadStatus.initial) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(s.loadingLabel),
                ],
              ),
            ),
          );
        }

        if (state.status == LoadStatus.error) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline_rounded,
                        size: 48, color: Colors.redAccent),
                    const SizedBox(height: 12),
                    Text(
                      state.errorMessage ?? 'Errore nel caricamento dei dati.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => context.read<MediciCubit>().loadData(),
                      child: Text(s.retry),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            return isWide
                ? _buildDesktopLayout(context, state)
                : _buildMobileLayout(context, state);
          },
        );
      },
    );
  }

  Widget _buildDesktopLayout(BuildContext context, MediciState state) {
    final cubit = context.read<MediciCubit>();
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.local_hospital_rounded,
                color: AppTheme.primaryTeal, size: 24),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                s.appTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
              ),
            ),
          ],
        ),
        actions: [
          const _LanguageSwitchPill(),
          const SizedBox(width: 4),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: () => HowToSwitchSheet.show(context),
            icon: const Icon(Icons.help_outline_rounded, size: 17),
            label: Text(s.howToSwitchButton),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: () => ExternalActions.openBugReport(
              title: s.isEn
                  ? 'Bug / data error report'
                  : 'Segnalazione bug / errore dati',
              body: s.isEn
                  ? '### Issue type\n'
                      '- [ ] Wrong address or pin\n'
                      '- [ ] Wrong phone number\n'
                      '- [ ] Website bug\n\n'
                      '### Details\n'
                  : '### Tipo di problema\n'
                      '- [ ] Indirizzo o pin errato\n'
                      '- [ ] Numero di telefono errato\n'
                      '- [ ] Bug del sito\n\n'
                      '### Dettagli\n',
            ),
            icon: const Icon(Icons.bug_report_outlined, size: 17),
            label: Text(s.reportBug),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            onPressed: ExternalActions.openCambioMedico,
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: Text(s.cambioMedicoPortal),
          ),
          IconButton(
            tooltip: s.infoTooltip,
            onPressed: () => _showInfoDialog(context, state),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Row(
        children: [
          Container(
            width: 430,
            decoration: const BoxDecoration(
              color: AppTheme.surfaceBg,
              border: Border(right: BorderSide(color: Color(0xFFE2E8F0))),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: AddressSearchBar(
                    geocodingService: widget.geocodingService,
                    userLocation: state.userLocation,
                    locatingGps: state.locatingGps,
                    onSelectLocation: cubit.setUserLocation,
                    onClearLocation: cubit.clearUserLocation,
                    onTapGps: cubit.locateWithGps,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: FilterBar(
                    filter: state.filter,
                    hasUserLocation: state.userLocation != null,
                    comuni: state.dataset?.comuni ?? const [],
                    allMedici: state.dataset?.medici ?? const [],
                    wrap: true,
                    onUpdateFilter: cubit.updateFilter,
                    onSetRadius: cubit.setRadiusKm,
                    onResetFilters: cubit.resetFilters,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: SelectionArea(
                    child: Column(
                      children: [
                        _ResultsSummaryStrip(
                          state: state,
                          onSelectSort: cubit.setSortOrder,
                          onTapInfo: () => _showInfoDialog(context, state),
                          onTapHowToSwitch: () =>
                              HowToSwitchSheet.show(context),
                        ),
                        Expanded(
                          child: _OfficesListView(
                            state: state,
                            onTapEntry: (e) =>
                                _onOfficeCardTapped(context, state, e),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: MediciMap(
              mapController: _mapController,
              clinics: state.filteredClinics,
              userLocation: state.userLocation,
              radiusKm: state.filter.radiusKm,
              selectedClinic: state.selectedClinic,
              selectedUsl: state.filter.usl,
              onSelectClinic: (c) => _onMapPinTapped(context, c),
              onLongPressMap: (pt) => _onMapLongPressed(context, pt),
              bottomControlPadding: 24,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context, MediciState state) {
    final cubit = context.read<MediciCubit>();
    final topPadding = MediaQuery.of(context).padding.top;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: MediciMap(
              mapController: _mapController,
              clinics: state.filteredClinics,
              userLocation: state.userLocation,
              radiusKm: state.filter.radiusKm,
              selectedClinic: state.selectedClinic,
              selectedUsl: state.filter.usl,
              onSelectClinic: (c) => _onMapPinTapped(context, c),
              onLongPressMap: (pt) => _onMapLongPressed(context, pt),
              mobileSheetExtentListenable: _mobileSheetExtent,
            ),
          ),
          Positioned(
            top: topPadding + 10,
            left: 12,
            right: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: AddressSearchBar(
                        geocodingService: widget.geocodingService,
                        userLocation: state.userLocation,
                        locatingGps: state.locatingGps,
                        onSelectLocation: cubit.setUserLocation,
                        onClearLocation: cubit.clearUserLocation,
                        onTapGps: cubit.locateWithGps,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const _LanguageSwitchPill(compact: true),
                    const SizedBox(width: 6),
                    Material(
                      color: Colors.white,
                      elevation: 2,
                      shadowColor: Colors.black12,
                      borderRadius: BorderRadius.circular(14),
                      child: IconButton(
                        tooltip: AppStrings.of(context).infoShortTooltip,
                        onPressed: () => _showInfoDialog(context, state),
                        icon: const Icon(Icons.info_outline_rounded,
                            color: AppTheme.primaryTeal),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilterBar(
                  filter: state.filter,
                  hasUserLocation: state.userLocation != null,
                  comuni: state.dataset?.comuni ?? const [],
                  allMedici: state.dataset?.medici ?? const [],
                  wrap: false,
                  onUpdateFilter: cubit.updateFilter,
                  onSetRadius: cubit.setRadiusKm,
                  onResetFilters: cubit.resetFilters,
                ),
              ],
            ),
          ),
          NotificationListener<DraggableScrollableNotification>(
            onNotification: (notification) {
              // Update ValueNotifier directly (zero HomeScreen/Map rebuilds during swipe!)
              if ((notification.extent - _mobileSheetExtent.value).abs() >=
                  0.004) {
                _mobileSheetExtent.value = notification.extent;
              }
              return false;
            },
            child: DraggableScrollableSheet(
              initialChildSize: 0.32,
              minChildSize: 0.14,
              maxChildSize: 0.86,
              snap: true,
              snapSizes: const [0.14, 0.36, 0.85],
              builder: (context, scrollController) {
                return RepaintBoundary(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: AppTheme.surfaceBg,
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(22)),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x280F172A),
                          blurRadius: 16,
                          offset: Offset(0, -4),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(22)),
                      // Put handle + summary strip inside CustomScrollView so dragging
                      // ANYWHERE on the sheet (handle, header, or cards) swipes smoothly!
                      child: _MobileOfficesSheetContent(
                        state: state,
                        scrollController: scrollController,
                        onTapEntry: (e) =>
                            _onOfficeCardTapped(context, state, e),
                        onSelectSort: cubit.setSortOrder,
                        onTapInfo: () => _showInfoDialog(context, state),
                        onTapHowToSwitch: () =>
                            HowToSwitchSheet.show(context),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageSwitchPill extends StatelessWidget {
  const _LanguageSwitchPill({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final lang = LocaleScope.languageOf(context);
    final s = AppStrings.of(context);
    return Semantics(
      button: true,
      label: s.languageTooltip,
      child: Tooltip(
        message: s.languageTooltip,
        child: Material(
          color: Colors.white,
          elevation: compact ? 2 : 0,
          shadowColor: Colors.black12,
          borderRadius: BorderRadius.circular(compact ? 14 : 10),
          child: InkWell(
            borderRadius: BorderRadius.circular(compact ? 14 : 10),
            onTap: () => LocaleScope.toggleLanguage(context),
            child: Container(
              height: compact ? 48 : 34,
              padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(compact ? 14 : 10),
                border: compact
                    ? null
                    : Border.all(color: const Color(0xFFCBD5E1)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.language_rounded,
                    size: 16,
                    color: AppTheme.primaryTeal,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    lang == AppLanguage.it ? 'IT' : 'EN',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultsSummaryStrip extends StatelessWidget {
  const _ResultsSummaryStrip({
    required this.state,
    this.onSelectSort,
    this.onTapInfo,
    this.onTapHowToSwitch,
  });

  final MediciState state;
  final ValueChanged<SortOrder>? onSelectSort;
  final VoidCallback? onTapInfo;
  final VoidCallback? onTapHowToSwitch;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final offices = state.filteredOffices.length;
    final doctors = state.uniqueDoctorsCount;
    final hasLoc = state.userLocation != null;
    final updatedAt = state.dataset?.effectiveUpdatedAt;
    final effectiveSort = state.filter.effectiveSortOrder(hasLocation: hasLoc);

    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.resultsCount(doctors, offices),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _SortOrderMenu(
                  effectiveSort: effectiveSort,
                  hasLocation: hasLoc,
                  onSelectSort: onSelectSort,
                ),
              ],
            ),
            if (updatedAt != null || onTapHowToSwitch != null) ...[
              const SizedBox(height: 3),
              Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (updatedAt != null)
                    Tooltip(
                      message: s.dataInfoTooltip,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: onTapInfo,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 2,
                            horizontal: 2,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  s.dataUpdatedAt(
                                      ExternalActions.formatDateIt(updatedAt)),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppTheme.textMuted,
                                  ),
                                ),
                              ),
                              if (onTapInfo != null) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.info_outline_rounded,
                                  size: 14,
                                  color: AppTheme.textMuted,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (onTapHowToSwitch != null)
                    InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: onTapHowToSwitch,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 2,
                          horizontal: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.help_outline_rounded,
                              size: 13.5,
                              color: AppTheme.primaryTeal,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                s.howToSwitchButton,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.primaryTeal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (!hasLoc) ...[
              const SizedBox(height: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: AppTheme.primaryLight.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.tips_and_updates_outlined,
                        size: 16, color: AppTheme.primaryTeal),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        s.enterAddressTip,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.primaryTeal,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SortOrderMenu extends StatelessWidget {
  const _SortOrderMenu({
    required this.effectiveSort,
    required this.hasLocation,
    required this.onSelectSort,
  });

  final SortOrder effectiveSort;
  final bool hasLocation;
  final ValueChanged<SortOrder>? onSelectSort;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return PopupMenuButton<SortOrder>(
      tooltip: s.sortMenuTooltip,
      initialValue: effectiveSort,
      onSelected: (order) => onSelectSort?.call(order),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Colors.white,
      itemBuilder: (_) => [
        for (final order in SortOrder.values)
          PopupMenuItem<SortOrder>(
            value: order,
            enabled: order != SortOrder.distance || hasLocation,
            child: Row(
              children: [
                Icon(
                  order == effectiveSort
                      ? Icons.check_rounded
                      : Icons.circle_outlined,
                  size: 16,
                  color: order == effectiveSort
                      ? AppTheme.primaryTeal
                      : Colors.transparent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.sortOptionTitle(order),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: order == effectiveSort
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: (order == SortOrder.distance && !hasLocation)
                              ? AppTheme.textMuted
                              : AppTheme.textPrimary,
                        ),
                      ),
                      if (order == SortOrder.distance && !hasLocation)
                        Text(
                          s.sortDistanceNeedsAddress,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.swap_vert_rounded,
              size: 14,
              color: AppTheme.primaryTeal,
            ),
            const SizedBox(width: 3),
            Text(
              s.sortLabelFor(effectiveSort),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(width: 1),
            const Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: AppTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _OfficesListView extends StatelessWidget {
  const _OfficesListView({
    required this.state,
    required this.onTapEntry,
  });

  final MediciState state;
  final ValueChanged<OfficeEntry> onTapEntry;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final items = state.filteredOffices;
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 16),
          const Icon(Icons.search_off_rounded,
              size: 44, color: Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          Text(
            s.noOfficesFound,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            s.noOfficesHint,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 16),
          Center(
            child: OutlinedButton(
              onPressed: () {
                final cubit = context.read<MediciCubit>();
                if (state.filter.radiusKm != null &&
                    state.userLocation != null) {
                  cubit.setRadiusKm(state.filter.radiusKm! * 2);
                } else {
                  cubit.resetFilters();
                }
              },
              child: Text(
                (state.filter.radiusKm != null && state.userLocation != null)
                    ? s.doubleRadius(state.filter.radiusKm! * 2)
                    : s.resetFilters,
              ),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
      itemCount: items.length,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final entry = items[index];
        final isSelected = state.selectedClinic?.locationKey ==
            entry.ambulatorio.locationKey;
        return OfficeCard(
          entry: entry,
          isSelected: isSelected,
          onTap: () => onTapEntry(entry),
        );
      },
    );
  }
}

/// Unified CustomScrollView for the mobile bottom sheet so swiping ANYWHERE
/// on the grab handle, summary header, tip banner, or clinic cards smoothly
/// drags the DraggableScrollableSheet up and down without rebuilding the map.
class _MobileOfficesSheetContent extends StatelessWidget {
  const _MobileOfficesSheetContent({
    required this.state,
    required this.scrollController,
    required this.onTapEntry,
    required this.onSelectSort,
    required this.onTapInfo,
    required this.onTapHowToSwitch,
  });

  final MediciState state;
  final ScrollController scrollController;
  final ValueChanged<OfficeEntry> onTapEntry;
  final ValueChanged<SortOrder> onSelectSort;
  final VoidCallback onTapInfo;
  final VoidCallback onTapHowToSwitch;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final items = state.filteredOffices;

    return CustomScrollView(
      controller: scrollController,
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 8),
                child: Center(
                  child: Container(
                    width: 44,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: const Color(0xFF94A3B8),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
              _ResultsSummaryStrip(
                state: state,
                onSelectSort: onSelectSort,
                onTapInfo: onTapInfo,
                onTapHowToSwitch: onTapHowToSwitch,
              ),
            ],
          ),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  const Icon(Icons.search_off_rounded,
                      size: 44, color: Color(0xFF94A3B8)),
                  const SizedBox(height: 12),
                  Text(
                    s.noOfficesFound,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.noOfficesHint,
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton(
                    onPressed: () {
                      final cubit = context.read<MediciCubit>();
                      if (state.filter.radiusKm != null &&
                          state.userLocation != null) {
                        cubit.setRadiusKm(state.filter.radiusKm! * 2);
                      } else {
                        cubit.resetFilters();
                      }
                    },
                    child: Text(
                      (state.filter.radiusKm != null &&
                              state.userLocation != null)
                          ? s.doubleRadius(state.filter.radiusKm! * 2)
                          : s.resetFilters,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
            sliver: SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final entry = items[index];
                final isSelected = state.selectedClinic?.locationKey ==
                    entry.ambulatorio.locationKey;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OfficeCard(
                    entry: entry,
                    isSelected: isSelected,
                    onTap: () => onTapEntry(entry),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}
