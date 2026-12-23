import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/cubit/medici_cubit.dart';
import 'package:scelta_medico_app/cubit/medici_state.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/external_actions.dart';
import 'package:scelta_medico_app/ui/utils/map_animator.dart';
import 'package:scelta_medico_app/ui/widgets/address_search_bar.dart';
import 'package:scelta_medico_app/ui/widgets/clinic_detail_sheet.dart';
import 'package:scelta_medico_app/ui/widgets/filter_bar.dart';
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

  @override
  void initState() {
    super.initState();
    _mapMover = SmoothMapMover(vsync: this, mapController: _mapController);
  }

  @override
  void dispose() {
    _mapMover.dispose();
    super.dispose();
  }

  void _onMapPinTapped(BuildContext context, ClinicGroup clinic) {
    context.read<MediciCubit>().selectClinic(clinic);
    ClinicDetailSheet.show(context, clinic);
  }

  void _onMapLongPressed(BuildContext context, LatLng point) {
    context.read<MediciCubit>().setCustomMapLocation(
          point.latitude,
          point.longitude,
        );
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Posizione di riferimento aggiornata sulla mappa'),
          duration: Duration(seconds: 2),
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
      ClinicDetailSheet.show(context, matchingClinic);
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
      ClinicDetailSheet.show(context, synthetic);
    }
  }

  void _showInfoDialog(BuildContext context, MediciState state) {
    final ds = state.dataset;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Scelta Medico Toscana'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            const Text(
              'Mappa interattiva per trovare il medico di famiglia (MMG) o pediatra (PLS) più vicino in tutta la Toscana.',
            ),
            const SizedBox(height: 12),
            Text(
              'Fonte dati: ESTAR ADIBA (Regione Toscana)\n'
              'Ultimo aggiornamento: ${ExternalActions.formatDateIt(ds?.generatedAt)}\n'
              'Medici nel catalogo: ${ds?.medici.length ?? 0}\n'
              'Ambulatori: ${ds?.totalAmbulatori ?? 0}',
              style: const TextStyle(fontSize: 13, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            const Text(
              'Suggerimento: puoi tenere premuto un punto sulla mappa per impostare manualmente la tua posizione di riferimento.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF475569)),
            ),
            const SizedBox(height: 12),
            const Text(
              'Per confermare ufficialmente il cambio medico usa il portale regionale con SPID/CIE/CNS.',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            const Text(
              'Contatti e segnalazioni',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Hai trovato un indirizzo sbagliato, un numero errato o un bug del sito? Segnalalo su GitHub (o direttamente dalla scheda di un ambulatorio).',
              style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () => ExternalActions.openBugReport(
                    title: 'Segnalazione bug / errore dati',
                    body: '### Tipo di problema\n'
                        '- [ ] Indirizzo o pin errato\n'
                        '- [ ] Numero di telefono errato\n'
                        '- [ ] Bug del sito\n\n'
                        '### Dettagli\n',
                  ),
                  icon: const Icon(Icons.bug_report_outlined, size: 17),
                  label: const Text('Segnala bug o errore'),
                ),
                TextButton.icon(
                  onPressed: ExternalActions.openRepository,
                  icon: const Icon(Icons.code_rounded, size: 17),
                  label: const Text('Progetto su GitHub'),
                ),
              ],
            ),
          ],
        ),
        ),
        actions: [
          TextButton(
            onPressed: ExternalActions.openCambioMedico,
            child: const Text('Apri Cambio Medico'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Chiudi'),
          ),
        ],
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
        if (state.status == LoadStatus.loading ||
            state.status == LoadStatus.initial) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Caricamento medici della Toscana…'),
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
                      child: const Text('Riprova'),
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
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.local_hospital_rounded,
                color: AppTheme.primaryTeal, size: 24),
            SizedBox(width: 10),
            Text(
              'Scelta Medico Toscana',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => ExternalActions.openBugReport(
              title: 'Segnalazione bug / errore dati',
              body: '### Tipo di problema\n'
                  '- [ ] Indirizzo o pin errato\n'
                  '- [ ] Numero di telefono errato\n'
                  '- [ ] Bug del sito\n\n'
                  '### Dettagli\n',
            ),
            icon: const Icon(Icons.bug_report_outlined, size: 17),
            label: const Text('Segnala bug'),
          ),
          TextButton.icon(
            onPressed: ExternalActions.openCambioMedico,
            icon: const Icon(Icons.open_in_new_rounded, size: 17),
            label: const Text('Portale Cambio Medico'),
          ),
          IconButton(
            tooltip: 'Informazioni e fonte dati',
            onPressed: () => _showInfoDialog(context, state),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          const SizedBox(width: 8),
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
                _ResultsSummaryStrip(state: state),
                Expanded(
                  child: _OfficesListView(
                    state: state,
                    onTapEntry: (e) => _onOfficeCardTapped(context, state, e),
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
              onSelectClinic: (c) => _onMapPinTapped(context, c),
              onLongPressMap: (pt) => _onMapLongPressed(context, pt),
              bottomControlPadding: 170,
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
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.white,
                      elevation: 2,
                      shadowColor: Colors.black12,
                      borderRadius: BorderRadius.circular(14),
                      child: IconButton(
                        tooltip: 'Informazioni',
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
          DraggableScrollableSheet(
            initialChildSize: 0.30,
            minChildSize: 0.14,
            maxChildSize: 0.86,
            snap: true,
            snapSizes: const [0.14, 0.34, 0.84],
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: AppTheme.surfaceBg,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x280F172A),
                      blurRadius: 16,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 8),
                    _ResultsSummaryStrip(state: state),
                    Expanded(
                      child: _OfficesListView(
                        state: state,
                        scrollController: scrollController,
                        onTapEntry: (e) =>
                            _onOfficeCardTapped(context, state, e),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ResultsSummaryStrip extends StatelessWidget {
  const _ResultsSummaryStrip({required this.state});
  final MediciState state;

  @override
  Widget build(BuildContext context) {
    final offices = state.filteredOffices.length;
    final doctors = state.uniqueDoctorsCount;
    final hasLoc = state.userLocation != null;
    final updatedAt = state.dataset?.generatedAt;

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
                    '$doctors ${doctors == 1 ? "medico" : "medici"} · $offices ${offices == 1 ? "ambulatorio" : "ambulatori"}',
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
                Flexible(
                  child: Text(
                    hasLoc ? 'Per distanza' : 'Per posti liberi',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            if (updatedAt != null) ...[
              const SizedBox(height: 2),
              Text(
                'Dati aggiornati al ${ExternalActions.formatDateIt(updatedAt)}',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.textMuted,
                ),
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
                child: const Row(
                  children: [
                    Icon(Icons.tips_and_updates_outlined,
                        size: 16, color: AppTheme.primaryTeal),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Inserisci il tuo indirizzo o premi il GPS per ordinare per distanza e filtrare entro N km.',
                        style: TextStyle(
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

class _OfficesListView extends StatelessWidget {
  const _OfficesListView({
    required this.state,
    required this.onTapEntry,
    this.scrollController,
  });

  final MediciState state;
  final ValueChanged<OfficeEntry> onTapEntry;
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final items = state.filteredOffices;
    if (items.isEmpty) {
      return ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 16),
          const Icon(Icons.search_off_rounded,
              size: 44, color: Color(0xFF94A3B8)),
          const SizedBox(height: 12),
          const Text(
            'Nessun ambulatorio trovato con i filtri attuali.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Prova ad aumentare il raggio in km, disattivare "Solo disponibili" o ampliare gli orari.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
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
                    ? 'Raddoppia il raggio (${(state.filter.radiusKm! * 2).toStringAsFixed(0)} km)'
                    : 'Ripristina filtri',
              ),
            ),
          ),
        ],
      );
    }

    return ListView.separated(
      controller: scrollController,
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
