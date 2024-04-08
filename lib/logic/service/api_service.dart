import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:scelta_medico_app/logic/model/doctors_data.dart';
import 'package:scelta_medico_app/logic/model/open_street_map_data.dart';

class APIService {
  String authority = '127.0.0.0:8080';
  // String authority = 'nominatim.openstreetmap.org';
  // https://servizi.estar.toscana.it/adiba/ambulatori.php?a=0&azienda=1813962
  Future<ResponseData> getData(uslCode) async {
    final headers = {
      HttpHeaders.contentTypeHeader: 'application/json',
      HttpHeaders.refererHeader: 'scelta_medico_app.debug'
    };
    final queryParameters = {
      'a': '0',
      'azienda': uslCode,
    };
    final uri = Uri.https(
        'servizi.estar.toscana.it', '/adiba/ambulatori.php', queryParameters);
    final response = await http.get(uri, headers: headers);
    return ResponseData.fromJson(jsonDecode(response.body));
  }

  Future<ResponseNominatim> getCityPosition(String cityName) async {
    final headers = {
      HttpHeaders.contentTypeHeader: 'application/json',
      // HttpHeaders.refererHeader: 'scelta_medico_app.debug'
    };
    final queryParameters = {
      'city': '$cityName',
      'country': 'Italy',
      'format': 'json',
    };
    final uri = Uri.http(authority, '/search', queryParameters);
    final response = await http.get(uri, headers: headers);
    return ResponseNominatim.fromJson(jsonDecode(response.body)[0]);
  }

  Future<ResponseNominatim?> getAddressPosition(String address) async {
    final headers = {
      HttpHeaders.contentTypeHeader: 'application/json',
      // HttpHeaders.refererHeader: 'scelta_medico_app.debug'
    };
    final queryParameters = {
      'q': address,
      'format': 'json',
    };
    final uri = Uri.http(authority, '/search', queryParameters);
    final response = await http.get(uri, headers: headers);
    if (response.body.isEmpty) return null;
    return ResponseNominatim.fromJson(jsonDecode(response.body)[0]);
  }
}
