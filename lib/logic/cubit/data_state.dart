part of 'data_cubit.dart';

@immutable
sealed class DataState {}

final class DataInitial extends DataState {}

final class DataRetrieved extends DataState {
  List<Medico> responseData;
  DataRetrieved({required this.responseData});
}

final class DataRetrieving extends DataState {}

final class DataAPIError extends DataState {
  String message;
  DataAPIError({required this.message});
}
