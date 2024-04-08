import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:scelta_medico_app/logic/cubit/data_cubit.dart';
import 'package:scelta_medico_app/logic/cubit/location_cubit.dart';
import 'package:scelta_medico_app/logic/service/locator.dart';
import 'package:scelta_medico_app/presentation/router/app_router.dart';

void main() {
  setupLocator();
  runApp(MyApp(
    appRouter: AppRouter(),
  ));
}

class MyApp extends StatelessWidget {
  final AppRouter appRouter;

  const MyApp({
    required this.appRouter,
  }) : super();

  @override
  Widget build(BuildContext myAppContext) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => DataCubit(),
        ),
        BlocProvider(
          create: (context) => LocationCubit(),
        ),
      ],
      child: MaterialApp(
        title: 'Ricerca Medico',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          visualDensity: VisualDensity.adaptivePlatformDensity,
        ),
        onGenerateRoute: appRouter.onGenerateRoute,
      ),
    );
  }
}
