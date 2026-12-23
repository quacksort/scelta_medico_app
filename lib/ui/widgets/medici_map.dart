import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
import 'package:scelta_medico_app/models/medico.dart';
import 'package:scelta_medico_app/models/search_filter.dart';
import 'package:scelta_medico_app/services/medici_filter_engine.dart';
import 'package:scelta_medico_app/ui/theme.dart';
import 'package:scelta_medico_app/ui/utils/map_animator.dart';
import 'package:url_launcher/url_launcher.dart';

class MediciMap extends StatefulWidget {
  const MediciMap({
    super.key,
    required this.mapController,
    required this.clinics,
    required this.userLocation,
    required this.radiusKm,
    required this.selectedClinic,
    required this.onSelectClinic,
    this.selectedUsl,
    this.onLongPressMap,
    this.bottomControlPadding = 16,
    this.mobileSheetExtentListenable,
  });

  final MapController mapController;
  final List<ClinicGroup> clinics;
  final UserLocation? userLocation;
  final double? radiusKm;
  final ClinicGroup? selectedClinic;
  final ValueChanged<ClinicGroup> onSelectClinic;
  final UslArea? selectedUsl;
  final ValueChanged<LatLng>? onLongPressMap;
  final double bottomControlPadding;
  final ValueListenable<double>? mobileSheetExtentListenable;

  @override
  State<MediciMap> createState() => _MediciMapState();
}

class _MediciMapState extends State<MediciMap> with TickerProviderStateMixin {
  static const LatLng _tuscanyCenter = LatLng(43.52, 11.15);
  static Map<UslArea, List<List<LatLng>>>? _cachedUslPolygons;
  double _currentZoom = 8.8;
  double? _cullMinLat;
  double? _cullMaxLat;
  double? _cullMinLon;
  double? _cullMaxLon;
  List<MapCluster>? _cachedClusters;
  List<Polygon>? _cachedBuiltPolygons;
  late final SmoothMapMover _mover;
  Map<UslArea, List<List<LatLng>>>? _uslPolygons;

  @override
  void initState() {
    super.initState();
    _mover = SmoothMapMover(vsync: this, mapController: widget.mapController);
    if (_cachedUslPolygons != null) {
      _uslPolygons = _cachedUslPolygons;
      _rebuildPolygonsCache();
    } else {
      _loadUslBoundaries();
    }
  }

  Future<void> _loadUslBoundaries() async {
    try {
      final raw = await rootBundle.loadString('assets/data/usl_boundaries.json');
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final parsed = <UslArea, List<List<LatLng>>>{};
      for (final area in UslArea.values) {
        final rings = decoded[area.id] as List<dynamic>? ?? const [];
        parsed[area] = [
          for (final ring in rings)
            [
              for (final pt in (ring as List<dynamic>))
                LatLng(
                  ((pt as List<dynamic>)[0] as num).toDouble(),
                  (pt[1] as num).toDouble(),
                ),
            ],
        ];
      }
      _cachedUslPolygons = parsed;
      if (mounted) {
        setState(() {
          _uslPolygons = parsed;
          _rebuildPolygonsCache();
        });
      }
    } catch (_) {
      // Optional visual overlay; ignore if unavailable in isolated widget tests
    }
  }

  void _rebuildPolygonsCache() {
    _cachedBuiltPolygons = _buildUslPolygons();
  }

  void _invalidateClusters() {
    _cachedClusters = null;
  }

  void _updateCullBounds(LatLngBounds visible) {
    final latSpan = (visible.north - visible.south).abs();
    final lonSpan = (visible.east - visible.west).abs();
    // Generous 40% padding around viewport so panning never causes edge pop-in
    final padLat = math.max(latSpan * 0.40, 0.04);
    final padLon = math.max(lonSpan * 0.40, 0.04);
    _cullMinLat = visible.south - padLat;
    _cullMaxLat = visible.north + padLat;
    _cullMinLon = visible.west - padLon;
    _cullMaxLon = visible.east + padLon;
  }

  bool _needsBoundsRefresh(LatLngBounds visible) {
    if (_cullMinLat == null) return true;
    // Refresh only when the visible viewport approaches/exits the padded window
    return visible.south < _cullMinLat! ||
        visible.north > _cullMaxLat! ||
        visible.west < _cullMinLon! ||
        visible.east > _cullMaxLon!;
  }

  @override
  void dispose() {
    _mover.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MediciMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.clinics, oldWidget.clinics)) {
      _invalidateClusters();
    }
    if (widget.selectedUsl != oldWidget.selectedUsl) {
      _rebuildPolygonsCache();
    }
    if (widget.userLocation != oldWidget.userLocation &&
        widget.userLocation != null) {
      final zoom = _zoomForRadius(widget.radiusKm);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _mover.animateTo(widget.userLocation!.point, zoom);
      });
    } else if (widget.radiusKm != oldWidget.radiusKm &&
        widget.userLocation != null) {
      final zoom = _zoomForRadius(widget.radiusKm);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _mover.animateTo(widget.userLocation!.point, zoom);
      });
    }
  }

  static double _zoomForRadius(double? km) {
    if (km == null) return 11.0;
    if (km <= 1.0) return 14.5;
    if (km <= 2.5) return 13.5;
    if (km <= 5.5) return 12.4;
    if (km <= 12.0) return 11.3;
    if (km <= 25.0) return 10.2;
    return 9.2;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final clusters = _cachedClusters ??= MediciFilterEngine.clusterClinics(
      widget.clinics,
      _currentZoom,
      minLat: _cullMinLat,
      maxLat: _cullMaxLat,
      minLon: _cullMinLon,
      maxLon: _cullMaxLon,
    );

    final regularMarkers = <Marker>[];
    Marker? selectedMarker;

    for (final cluster in clusters) {
      if (cluster.isSingleClinic) {
        final clinic = cluster.clinics.first;
        final isSelected =
            widget.selectedClinic?.locationKey == clinic.locationKey;
        final marker = _buildClinicMarker(clinic, s, isSelected: isSelected);
        if (isSelected) {
          selectedMarker = marker;
        } else {
          regularMarkers.add(marker);
        }
      } else {
        regularMarkers.add(_buildClusterMarker(cluster));
      }
    }

    final markers = <Marker>[
      ...regularMarkers,
      if (widget.userLocation != null)
        Marker(
          point: widget.userLocation!.point,
          width: 34,
          height: 34,
          child: _UserLocationDot(isGps: widget.userLocation!.isGps),
        ),
      if (selectedMarker != null) selectedMarker,
    ];

    final circles = <CircleMarker>[
      if (widget.userLocation != null &&
          widget.radiusKm != null &&
          widget.radiusKm! > 0)
        CircleMarker(
          point: widget.userLocation!.point,
          radius: widget.radiusKm! * 1000,
          useRadiusInMeter: true,
          color: AppTheme.userLocationBlue.withValues(alpha: 0.09),
          borderColor: AppTheme.userLocationBlue.withValues(alpha: 0.70),
          borderStrokeWidth: 2,
        ),
    ];

    return Stack(
      children: [
        RepaintBoundary(
          child: FlutterMap(
            mapController: widget.mapController,
            options: MapOptions(
              initialCenter: widget.userLocation?.point ?? _tuscanyCenter,
              initialZoom: widget.userLocation != null
                  ? _zoomForRadius(widget.radiusKm)
                  : 8.8,
              minZoom: 7.0,
              maxZoom: 18.5,
              onLongPress: widget.onLongPressMap == null
                  ? null
                  : (_, point) => widget.onLongPressMap!(point),
              onPositionChanged: (camera, hasGesture) {
                final zoomChanged = (camera.zoom - _currentZoom).abs() >= 0.35;
                final bounds = camera.visibleBounds;
                final boundsChanged = _needsBoundsRefresh(bounds);
                if (zoomChanged || boundsChanged) {
                  setState(() {
                    _currentZoom = camera.zoom;
                    _updateCullBounds(bounds);
                    _invalidateClusters();
                  });
                }
              },
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'it.toscana.scelta_medico_app',
              ),
              if (_cachedBuiltPolygons != null &&
                  _cachedBuiltPolygons!.isNotEmpty)
                PolygonLayer(polygons: _cachedBuiltPolygons!),
              if (circles.isNotEmpty) CircleLayer(circles: circles),
              MarkerLayer(markers: markers),
            ],
          ),
        ),
        if (widget.mobileSheetExtentListenable != null)
          ValueListenableBuilder<double>(
            valueListenable: widget.mobileSheetExtentListenable!,
            builder: (context, extent, _) {
              final screenHeight = MediaQuery.sizeOf(context).height;
              final pad = (screenHeight * extent.clamp(0.14, 0.50)) + 10;
              final show = extent <= 0.52;
              return _buildOverlayControls(s, bottomPadding: pad, show: show);
            },
          )
        else
          _buildOverlayControls(
            s,
            bottomPadding: widget.bottomControlPadding,
            show: true,
          ),
      ],
    );
  }

  Widget _buildOverlayControls(
    AppStrings s, {
    required double bottomPadding,
    required bool show,
  }) {
    return IgnorePointer(
      ignoring: !show,
      child: AnimatedOpacity(
        opacity: show ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 140),
        child: Stack(
          children: [
            Positioned(
              left: 10,
              right: 68,
              bottom: bottomPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _MapLegendPill(),
                  const SizedBox(height: 6),
                  Material(
                    color: Colors.white.withValues(alpha: 0.88),
                    borderRadius: BorderRadius.circular(6),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Padding(
                        padding:
                            EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        child: Text(
                          '© OpenStreetMap contributors',
                          style:
                              TextStyle(fontSize: 11, color: Color(0xFF334155)),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: 12,
              bottom: bottomPadding,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.userLocation != null) ...[
                    _MapControlButton(
                      tooltip: s.mapCenterTooltip,
                      icon: Icons.center_focus_strong_rounded,
                      onTap: () => _mover.animateTo(
                        widget.userLocation!.point,
                        _zoomForRadius(widget.radiusKm),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  _MapControlButton(
                    tooltip: s.mapZoomInTooltip,
                    icon: Icons.add_rounded,
                    onTap: () => _mover.animateTo(
                      widget.mapController.camera.center,
                      math.min(widget.mapController.camera.zoom + 1.2, 18.0),
                      duration: const Duration(milliseconds: 260),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _MapControlButton(
                    tooltip: s.mapZoomOutTooltip,
                    icon: Icons.remove_rounded,
                    onTap: () => _mover.animateTo(
                      widget.mapController.camera.center,
                      math.max(widget.mapController.camera.zoom - 1.2, 7.0),
                      duration: const Duration(milliseconds: 260),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Polygon> _buildUslPolygons() {
    final polys = _uslPolygons;
    if (polys == null) return const [];
    const colors = {
      UslArea.centro: Color(0xFF0F766E),
      UslArea.nordOvest: Color(0xFF2563EB),
      UslArea.sudEst: Color(0xFFD97706),
    };
    final result = <Polygon>[];
    final selected = widget.selectedUsl;
    // Draw unselected first so selected AUSL border sits cleanly on top
    final ordered = [
      for (final u in UslArea.values)
        if (u != selected) u,
      if (selected != null) selected,
    ];
    for (final usl in ordered) {
      final base = colors[usl]!;
      final isSelected = selected == usl;
      final hasSelection = selected != null;
      final borderAlpha = isSelected ? 0.65 : (hasSelection ? 0.16 : 0.34);
      final fillAlpha = isSelected ? 0.06 : 0.0;
      final strokeWidth = isSelected ? 2.4 : 1.3;
      for (final ring in polys[usl] ?? const <List<LatLng>>[]) {
        if (ring.length < 3) continue;
        result.add(
          Polygon(
            points: ring,
            color: base.withValues(alpha: fillAlpha),
            borderColor: base.withValues(alpha: borderAlpha),
            borderStrokeWidth: strokeWidth,
          ),
        );
      }
    }
    return result;
  }

  Marker _buildClinicMarker(
    ClinicGroup clinic,
    AppStrings s, {
    required bool isSelected,
  }) {
    final hasAvail = clinic.hasAnyAvailable;
    final count = clinic.entries.length;
    final availCount = clinic.availableDoctorsCount;
    final bg = isSelected
        ? AppTheme.selectedPin
        : (hasAvail ? AppTheme.availableGreen : AppTheme.fullSlate);

    final semanticLabel = s.mapClinicSemantic(
      address: clinic.ubicazione,
      comune: clinic.comune,
      count: count,
      availCount: availCount,
    );

    return Marker(
      point: clinic.point,
      width: isSelected ? 60 : 44,
      height: isSelected ? 60 : 44,
      alignment: Alignment.center,
      child: Semantics(
        button: true,
        selected: isSelected,
        label: semanticLabel,
        hint: 'Attiva per aprire i dettagli dell\'ambulatorio',
        child: Focus(
          child: GestureDetector(
            onTap: () => widget.onSelectClinic(clinic),
            child: Tooltip(
              message:
                  '${clinic.ubicazione}, ${clinic.comune} ($count ${count == 1 ? "medico" : "medici"})',
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: isSelected ? 54 : 36,
                  height: isSelected ? 54 : 36,
                  padding: EdgeInsets.all(isSelected ? 5 : 0),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppTheme.selectedPin.withValues(alpha: 0.28)
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: bg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: isSelected ? 3.2 : 2.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isSelected
                              ? AppTheme.selectedPin.withValues(alpha: 0.55)
                              : const Color(0x400F172A),
                          blurRadius: isSelected ? 12 : 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Center(
                      child: count > 1
                          ? Text(
                              '$count',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: isSelected ? 15 : 13,
                              ),
                            )
                          : Icon(
                              !hasAvail
                                  ? Icons.block_rounded
                                  : (clinic.entries.first.medico.tipologia ==
                                          DoctorType.pls
                                      ? Icons.child_care_rounded
                                      : Icons.local_hospital_rounded),
                              color: Colors.white,
                              size: isSelected ? 22 : 17,
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Marker _buildClusterMarker(MapCluster cluster) {
    final total = cluster.totalDoctors;
    final hasAvail = cluster.availableDoctors > 0;
    final size = total >= 50 ? 48.0 : (total >= 15 ? 44.0 : 40.0);
    // Distinct Deep Indigo rounded square so clusters never look like green clinic circles
    final bg = hasAvail ? AppTheme.clusterIndigo : AppTheme.fullSlate;

    return Marker(
      point: cluster.center,
      width: size + 4,
      height: size + 4,
      child: Semantics(
        button: true,
        label:
            'Gruppo di ${cluster.clinics.length} ambulatori con $total medici, '
            '${cluster.availableDoctors} con posti disponibili',
        hint: 'Attiva per ingrandire la mappa su questo gruppo',
        child: GestureDetector(
          onTap: () {
            final nextZoom = math.min(_currentZoom + 2.2, 16.0);
            _mover.animateTo(cluster.center, nextZoom);
          },
          child: Tooltip(
            message:
                'Gruppo: ${cluster.clinics.length} ambulatori ($total medici) — clicca per ingrandire',
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  color: bg.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x400F172A),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Center(
                  child: Text(
                    '$total',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UserLocationDot extends StatelessWidget {
  const _UserLocationDot({required this.isGps});
  final bool isGps;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: isGps ? 'La tua posizione GPS' : 'Il tuo indirizzo selezionato',
      child: Container(
        decoration: BoxDecoration(
          color: AppTheme.userLocationBlue.withValues(alpha: 0.22),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: AppTheme.userLocationBlue,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x401D4ED8),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapLegendPill extends StatelessWidget {
  const _MapLegendPill();

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Semantics(
      container: true,
      label: s.isEn
          ? 'Map legend: green circle available clinic, '
              'indigo square clinic cluster, '
              'orange circle selected clinic, '
              'grey circle full clinic, blue dot your location'
          : 'Legenda mappa: cerchio verde ambulatorio disponibile, '
              'riquadro indaco gruppo di ambulatori, '
              'cerchio arancione ambulatorio selezionato, '
              'cerchio grigio completo, punto blu la tua posizione',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFCBD5E1)),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F0F172A),
                blurRadius: 6,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [
              _LegendItem(
                color: AppTheme.availableGreen,
                label: s.mapLegendClinic,
                isSquare: false,
              ),
              _LegendItem(
                color: AppTheme.clusterIndigo,
                label: s.mapLegendCluster,
                isSquare: true,
              ),
              _LegendItem(
                color: AppTheme.selectedPin,
                label: s.mapLegendSelected,
                isSquare: false,
              ),
              _LegendItem(
                color: AppTheme.fullSlate,
                label: s.mapLegendFull,
                isSquare: false,
              ),
              _LegendItem(
                color: AppTheme.userLocationBlue,
                label: s.mapLegendYou,
                isSquare: false,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.isSquare,
  });
  final Color color;
  final String label;
  final bool isSquare;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            shape: isSquare ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: isSquare ? BorderRadius.circular(3) : null,
            border: Border.all(color: Colors.white, width: 1.2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Tooltip(
            message: tooltip,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, size: 22, color: AppTheme.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}
