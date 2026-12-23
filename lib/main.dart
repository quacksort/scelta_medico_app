import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:scelta_medico_app/cubit/medici_cubit.dart';
import 'package:scelta_medico_app/l10n/app_strings.dart';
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

class SceltaMedicoApp extends StatefulWidget {
  const SceltaMedicoApp({
    super.key,
    this.repository,
    this.geocodingService,
    this.locationService,
    this.initialLanguage = AppLanguage.it,
  });

  final DatasetRepository? repository;
  final GeocodingService? geocodingService;
  final LocationService? locationService;
  final AppLanguage initialLanguage;

  @override
  State<SceltaMedicoApp> createState() => _SceltaMedicoAppState();
}

class _SceltaMedicoAppState extends State<SceltaMedicoApp> {
  late final ValueNotifier<AppLanguage> _languageNotifier;
  late final DatasetRepository _repo;
  late final GeocodingService _geo;
  late final LocationService _loc;

  @override
  void initState() {
    super.initState();
    _languageNotifier = ValueNotifier<AppLanguage>(widget.initialLanguage);
    _repo = widget.repository ?? DatasetRepository();
    _geo = widget.geocodingService ?? GeocodingService();
    _loc = widget.locationService ?? LocationService();
  }

  @override
  void dispose() {
    _languageNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LocaleScope(
      notifier: _languageNotifier,
      child: BlocProvider(
        create: (_) => MediciCubit(
          repository: _repo,
          geocodingService: _geo,
          locationService: _loc,
        )..loadData(),
        child: ValueListenableBuilder<AppLanguage>(
          valueListenable: _languageNotifier,
          builder: (context, lang, _) {
            final s = AppStrings(lang);
            return MaterialApp(
              title: s.appTitle,
              locale: lang.locale,
              debugShowCheckedModeBanner: false,
              theme: AppTheme.build(),
              home: SelectionArea(
                child: HomeScreen(geocodingService: _geo),
              ),
            );
          },
        ),
      ),
    );
  }
}
