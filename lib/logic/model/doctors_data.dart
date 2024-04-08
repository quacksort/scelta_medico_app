// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:scelta_medico_app/logic/enums/enum.dart';

class ResponseData {
  String? esito;
  String? messaggio;
  List<Medico>? medici;

  ResponseData({this.esito, this.messaggio, this.medici});

  ResponseData.fromJson(Map<String, dynamic> json) {
    esito = json['esito'];
    messaggio = json['messaggio'];
    if (json['medici'] != null) {
      medici = <Medico>[];
      json['medici'].forEach((v) {
        medici!.add(new Medico.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['esito'] = this.esito;
    data['messaggio'] = this.messaggio;
    if (this.medici != null) {
      data['medici'] = this.medici!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Medico {
  String? nome;
  String? cognome;
  String? tipologia;
  String? ambito;
  String? codiceRegionale;
  String? scelteDisponibili;
  String? id;
  List<Ambulatorio>? ambulatori;

  Medico(
      {this.nome,
      this.cognome,
      this.tipologia,
      this.ambito,
      this.codiceRegionale,
      this.scelteDisponibili,
      this.id,
      this.ambulatori});

  Medico.fromJson(Map<String, dynamic> json) {
    nome = json['nome'];
    cognome = json['cognome'];
    tipologia = json['tipologia'];
    ambito = json['ambito'];
    codiceRegionale = json['codice_regionale'];
    scelteDisponibili = json['scelte_disponibili'];
    id = json['id'];
    if (json['ambulatori'] != null) {
      ambulatori = <Ambulatorio>[];
      json['ambulatori'].forEach((v) {
        ambulatori!.add(new Ambulatorio.fromJson(v));
      });
    }
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['nome'] = this.nome;
    data['cognome'] = this.cognome;
    data['tipologia'] = this.tipologia;
    data['ambito'] = this.ambito;
    data['codice_regionale'] = this.codiceRegionale;
    data['scelte_disponibili'] = this.scelteDisponibili;
    data['id'] = this.id;
    if (this.ambulatori != null) {
      data['ambulatori'] = this.ambulatori!.map((v) => v.toJson()).toList();
    }
    return data;
  }
}

class Ambulatorio {
  String? orario;
  String? telefono;
  String? segreteria;
  String? comune;
  String? ubicazione;
  String? principale;

  Ambulatorio(
      {this.orario,
      this.telefono,
      this.segreteria,
      this.comune,
      this.ubicazione,
      this.principale});

  Ambulatorio.fromJson(Map<String, dynamic> json) {
    orario = json['orario'];
    telefono = json['telefono'];
    segreteria = json['segreteria'];
    comune = json['comune'];
    ubicazione = json['ubicazione'];
    principale = json['principale'];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = new Map<String, dynamic>();
    data['orario'] = this.orario;
    data['telefono'] = this.telefono;
    data['segreteria'] = this.segreteria;
    data['comune'] = this.comune;
    data['ubicazione'] = this.ubicazione;
    data['principale'] = this.principale;
    return data;
  }
}

class FasciaOraria {
  WeekDayEnum giorno;
  TimeOfDay start;
  TimeOfDay end;
  FasciaOraria({
    required this.giorno,
    required this.start,
    required this.end,
  });

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'giorno': giorno.toString(),
      'start': DateTime(1, 1, 1, start.hour, start.minute).toIso8601String(),
      'end': DateTime(1, 1, 1, end.hour, end.minute).toIso8601String(),
    };
  }

  factory FasciaOraria.fromMap(Map<String, dynamic> map) {
    return FasciaOraria(
      giorno: WeekDayEnum.fromString(map['giorno']),
      start: TimeOfDay.fromDateTime(DateTime.parse(map['start'])),
      end: TimeOfDay.fromDateTime(DateTime.parse(map['end'])),
    );
  }

  String toJson() => json.encode(toMap());

  factory FasciaOraria.fromJson(String source) =>
      FasciaOraria.fromMap(json.decode(source) as Map<String, dynamic>);
}

class MapMedico {
  List<FasciaOraria> fasceOrarie;
  String? telefono;
  String? segreteria;
  String? cellulare;
  bool principale;
  String? nome;
  String? cognome;
  String? tipologia;
  String? ambito;
  String? codiceRegionale;
  int? scelteDisponibili;
  String? id;
  MapMedico({
    required this.fasceOrarie,
    this.telefono,
    this.segreteria,
    this.cellulare,
    required this.principale,
    this.nome,
    this.cognome,
    this.tipologia,
    this.ambito,
    this.codiceRegionale,
    this.scelteDisponibili,
    this.id,
  });
}

class MapLocation {
  String comune;
  String ubicazione;
  double lat;
  double lon;
  List<MapMedico> medici = [];
  MapLocation({
    required this.comune,
    required this.ubicazione,
    required this.lat,
    required this.lon,
  });
}
