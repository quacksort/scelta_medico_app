import 'package:flutter/material.dart';
import 'package:scelta_medico_app/presentation/screens/home_screen.dart';

class AppRouter {
  Route onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/':
        return MaterialPageRoute(
          builder: (_) => HomeScreen(),
        );
      //   case '/second':
      //     return MaterialPageRoute(
      //       builder: (_) => SecondScreen(
      //         title: "Second Screen",
      //         color: Colors.redAccent,
      //       ),
      //     );
      //   case '/third':
      //     return MaterialPageRoute(
      //       builder: (_) => ThirdScreen(
      //         title: "Thirst Screen",
      //         color: Colors.greenAccent,
      //       ),
      //     );
      default:
        return MaterialPageRoute(
          builder: (_) => HomeScreen(),
        );
    }
  }
}
