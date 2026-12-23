import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:scelta_medico_app/cubit/medici_cubit.dart';
import 'package:scelta_medico_app/services/dataset_repository.dart';
import 'package:scelta_medico_app/services/geocoding_service.dart';
import 'package:scelta_medico_app/services/location_service.dart';
import 'package:scelta_medico_app/ui/screens/home_screen.dart';
import 'package:scelta_medico_app/ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    SemanticsBinding.instance.ensureSemantics();
  }
  runApp(const SceltaMedicoApp());
}

class SceltaMedicoApp extends StatelessWidget {
  const SceltaMedicoApp({
    super.key,
    this.repository,
    this.geocodingService,
    this.locationService,
  });

  final DatasetRepository? repository;
  final GeocodingService? geocodingService;
  final LocationService? locationService;

  @override
  Widget build(BuildContext context) {
    final repo = repository ?? DatasetRepository();
    final geo = geocodingService ?? GeocodingService();
    final loc = locationService ?? LocationService();

    return BlocProvider(
      create: (_) => MediciCubit(
        repository: repo,
        geocodingService: geo,
        locationService: loc,
      )..loadData(),
      child: MaterialApp(
        title: 'Scelta Medico Toscana',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(),
        home: SelectionArea(
          child: HomeScreen(geocodingService: geo),
        ),
      ),
    );
  }
}
