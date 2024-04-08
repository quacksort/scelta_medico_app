import 'package:flutter/foundation.dart';

enum UslEnum {
  ToscanaCentro('1813960'),
  ToscanaSudEst('1813961'),
  ToscanaNordOvest('1813962');

  const UslEnum(this.value);
  final String value;

  factory UslEnum.fromString(String v) {
    return UslEnum.values.firstWhere((e) => e.toString() == 'UslEnum.$v');
  }
}

enum WeekDayEnum {
  Lun,
  Mar,
  Mer,
  Gio,
  Ven,
  Sab,
  Dom;

  factory WeekDayEnum.fromString(String v) {
    return WeekDayEnum.values
        .firstWhere((e) => e.toString() == 'WeekDayEnum.$v');
  }
}
