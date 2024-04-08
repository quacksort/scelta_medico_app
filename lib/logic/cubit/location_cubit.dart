import 'package:bloc/bloc.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:scelta_medico_app/logic/enums/enum.dart';
import 'package:scelta_medico_app/logic/model/doctors_data.dart';
import 'package:scelta_medico_app/logic/model/open_street_map_data.dart';
import 'package:scelta_medico_app/logic/service/api_service.dart';

part 'location_state.dart';

class LocationCubit extends Cubit<LocationState> {
  LocationCubit() : super(LocationInitial());
  final getIt = GetIt.instance;
  Map<String, ResponseNominatim> queryCache = {};

  Future<void> setCityName(
      String cityName, List<Medico> data, bool mmg, bool pediatri) async {
    emit(LocationRetrieving());
    try {
      if (queryCache[cityName] == null) {
        ResponseNominatim cityLoc =
            await getIt<APIService>().getCityPosition(cityName);
        queryCache[cityName] = cityLoc;
      }
      ResponseNominatim cityLoc = queryCache[cityName]!;
      Map<String, MapLocation> ambulatori = {};
      data.forEach((m) {
        var contattTelefonica = m.ambulatori
            ?.where(
                (a) => a.ubicazione!.startsWith('CONTATTABILITA\' TELEFONICA'))
            .firstOrNull;
        String? cellulare =
            contattTelefonica?.telefono ?? contattTelefonica?.segreteria!;
        m.ambulatori?.forEach((a) async {
          if (ambulatori[a.ubicazione] == null &&
              !a.ubicazione!.startsWith('CONTATTABILITA\' TELEFONICA')) {
            if (queryCache[a.ubicazione] == null) {
              String cleanAddress = a.ubicazione!;
              var reg = RegExp(r'^.*\s(\w\.\s).*$');
              reg.allMatches(cleanAddress).forEach((match) {
                cleanAddress = cleanAddress.replaceAll(match.group(1)!, '');
              });
              // await Future.delayed(const Duration(seconds: 1));
              ResponseNominatim? location =
                  await getIt<APIService>().getAddressPosition(cleanAddress);
              queryCache[a.ubicazione!] = location!;
            }
            ResponseNominatim location = queryCache[a.ubicazione]!;
            ambulatori[a.ubicazione!] = MapLocation(
                comune: cityName,
                ubicazione: a.ubicazione!,
                lat: double.parse(location.lat!),
                lon: double.parse(location.lon!));
            if ((m.tipologia == 'MMG' && mmg) ||
                (m.tipologia == 'PLS' && pediatri) && a.comune == cityName) {
              ambulatori[a.ubicazione!]?.medici.add(MapMedico(
                    telefono: a.telefono,
                    segreteria: a.segreteria,
                    cellulare: cellulare,
                    principale: a.principale == ('Y'),
                    fasceOrarie: getFasceOrarieFromString(a.orario!),
                    nome: m.nome,
                    cognome: m.cognome,
                    ambito: m.ambito,
                    codiceRegionale: m.codiceRegionale,
                    tipologia: m.tipologia,
                    scelteDisponibili: int.parse(m.scelteDisponibili!),
                    id: m.id,
                  ));
            }
          }
        });
      });
      emit(LocationRetrieved(
          cityLat: double.parse(cityLoc.lat!),
          cityLon: double.parse(cityLoc.lon!),
          ambulatori: Map.from(ambulatori)));
    } catch (exception, stack) {
      emit(LocationAPIError(message: exception.toString()));
    }
  }

  List<FasciaOraria> getFasceOrarieFromString(String str) {
    List<FasciaOraria> orari = [];
    // "Lun Mer Ven : 10:00 - 13:00; Gio : 16:00 - 19:00; "

    str.split('; ').forEach((f) {
      if (f.isNotEmpty) {
        var giornoOrario = f.split(' : ');
        assert(giornoOrario.length == 2);
        List<WeekDayEnum> giorni = giornoOrario[0]
            .split(' ')
            .map((e) => WeekDayEnum.fromString(e))
            .toList();
        var orarioStartEnd = giornoOrario[1].split(' - ');
        var orarioStartStr = orarioStartEnd[0].split(':');
        var orarioEndStr = orarioStartEnd[1].split(':');
        TimeOfDay orarioStart = TimeOfDay(
            hour: int.parse(orarioStartStr[0]),
            minute: int.parse(orarioStartStr[1]));
        TimeOfDay orarioEnd = TimeOfDay(
            hour: int.parse(orarioEndStr[0]),
            minute: int.parse(orarioEndStr[1]));
        giorni.forEach((giorno) {
          orari.add(
              FasciaOraria(giorno: giorno, start: orarioStart, end: orarioEnd));
        });
      }
    });
    return orari;
  }
}
