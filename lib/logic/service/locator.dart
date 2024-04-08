import 'package:get_it/get_it.dart';
import 'package:scelta_medico_app/logic/service/api_service.dart';

final locator = GetIt.I;
void setupLocator() {
  locator.registerSingleton<APIService>(APIService());
}
