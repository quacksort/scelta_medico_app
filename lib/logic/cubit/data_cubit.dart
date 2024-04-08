import 'package:bloc/bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:meta/meta.dart';
import 'package:scelta_medico_app/logic/enums/enum.dart';
import 'package:scelta_medico_app/logic/model/doctors_data.dart';
import 'package:scelta_medico_app/logic/service/api_service.dart';

part 'data_state.dart';

class DataCubit extends Cubit<DataState> {
  DataCubit() : super(DataInitial());
  final getIt = GetIt.instance;
  var responseDataCache = <UslEnum, List<Medico>>{};

  void getData(String uslName) {
    emit(DataRetrieving());
    UslEnum usl = UslEnum.fromString(uslName);
    if (responseDataCache[usl] != null) {
      return emit(
          DataRetrieved(responseData: List.from(responseDataCache[usl]!)));
    } else {
      getIt<APIService>().getData(usl.value).then((data) {
        if (data.medici != null) {
          responseDataCache[usl] = data.medici!;
          return emit(
              DataRetrieved(responseData: List.from(responseDataCache[usl]!)));
        } else
          return emit(DataAPIError(message: 'API Error: \n${data.toJson()}'));
      }).onError(
          (error, stackTrace) => emit(DataAPIError(message: error.toString())));
    }
  }
}
