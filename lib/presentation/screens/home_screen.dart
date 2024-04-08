// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:scelta_medico_app/logic/cubit/data_cubit.dart';
import 'package:scelta_medico_app/logic/cubit/location_cubit.dart';
import 'package:scelta_medico_app/logic/model/doctors_data.dart';
import 'package:scelta_medico_app/logic/model/primitive_wrapper.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:scelta_medico_app/logic/extensions/string_case_extension.dart';

class HomeScreen extends StatefulWidget {
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  PrimitiveWrapper uslSelectionValue = PrimitiveWrapper(null);
  PrimitiveWrapper comuneSelectionValue = PrimitiveWrapper(null);
  PrimitiveWrapper mmgSelectionValue = PrimitiveWrapper(true);
  PrimitiveWrapper pediatraSelectionValue = PrimitiveWrapper(false);
  late List<Medico> currentData;

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      child: MultiBlocListener(
        listeners: [
          BlocListener<DataCubit, DataState>(
            listenWhen: (previous, current) => current is DataAPIError,
            listener: (context, state) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text((state as DataAPIError).message),
                backgroundColor: Colors.redAccent,
              ));
            },
          ),
          BlocListener<LocationCubit, LocationState>(
            listenWhen: (previous, current) => current is LocationAPIError,
            listener: (context, state) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text((state as LocationAPIError).message),
                backgroundColor: Colors.redAccent,
              ));
            },
          ),
        ],
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Ricerca Medico di Famiglia'),
          ),
          body: ListView(
            scrollDirection: Axis.vertical,
            shrinkWrap: true,
            children: [
              // Filtro per USL
              ListTile(
                title: const Text('Seleziona USL'),
                trailing: Wrap(
                  children: [
                    DropdownButton<String>(
                      value: uslSelectionValue.value,
                      items: toDropdownMenu([
                        DropdownItem(
                            text: 'Toscana Centro', value: 'ToscanaCentro'),
                        DropdownItem(
                            text: 'Toscana Sud-Est', value: 'ToscanaSudEst'),
                        DropdownItem(
                            text: 'Toscana Nord-Ovest',
                            value: 'ToscanaNordOvest')
                      ]),
                      onChanged: (String? newValue) {
                        setState(() {
                          uslSelectionValue.value = newValue!;
                          comuneSelectionValue.value = null;
                          context
                              .read<DataCubit>()
                              .getData(uslSelectionValue.value);
                        });
                      },
                    ),
                    BlocBuilder<DataCubit, DataState>(
                        builder: (context, state) {
                      if (state is DataRetrieving) {
                        return const CircularProgressIndicator();
                      } else {
                        return const SizedBox.shrink();
                      }
                    }),
                  ],
                ),
              ),
              BlocBuilder<DataCubit, DataState>(
                builder: (context, state) {
                  List<DropdownItem> items = [];
                  Set<String> comuni = {};
                  if (state is DataRetrieved) {
                    currentData = state.responseData;
                    currentData.forEach((m) {
                      m.ambulatori?.forEach((a) {
                        comuni.add(a.comune!);
                      });
                    });
                    items = (comuni.toList()..sort())
                        .map((it) =>
                            DropdownItem(text: it.toTitleCase(), value: it))
                        .toList();
                  }
                  return ListTile(
                    title: const Text('Seleziona Comune'),
                    trailing: DropdownButton<String>(
                      value: comuneSelectionValue.value,
                      items: toDropdownMenu(items),
                      onChanged: (String? newValue) {
                        setState(() {
                          comuneSelectionValue.value = newValue!;
                          context.read<LocationCubit>().setCityName(
                              comuneSelectionValue.value,
                              currentData,
                              mmgSelectionValue.value,
                              pediatraSelectionValue.value);
                        });
                      },
                    ),
                  );
                },
              ),
              CheckboxListTile(
                  title: const Text("Cerca Medici di Medicina Generale"),
                  value: mmgSelectionValue.value,
                  onChanged: (value) {
                    setState(() {
                      mmgSelectionValue.value = value!;
                      context.read<LocationCubit>().setCityName(
                          comuneSelectionValue.value,
                          currentData,
                          mmgSelectionValue.value,
                          pediatraSelectionValue.value);
                    });
                  }),
              CheckboxListTile(
                  title: const Text("Cerca Pediatri"),
                  value: pediatraSelectionValue.value,
                  onChanged: (value) {
                    setState(() {
                      pediatraSelectionValue.value = value!;
                      context.read<LocationCubit>().setCityName(
                          comuneSelectionValue.value,
                          currentData,
                          mmgSelectionValue.value,
                          pediatraSelectionValue.value);
                    });
                  }),

              // Mappa per la posizione dell'ambulatorio
              SizedBox(
                  height: 300.0,
                  child: BlocBuilder<LocationCubit, LocationState>(
                    builder: (context, state) {
                      if (state is LocationRetrieving) {
                        return CircularProgressIndicator();
                      }
                      if (state is LocationRetrieved) {
                        var markers = state.ambulatori.values
                            .map((a) => Marker(
                                  point: LatLng(a.lat, a.lon),
                                  width: 100,
                                  height: 100,
                                  child: Icon(
                                    Icons.place,
                                    color: Colors.orangeAccent,
                                  ),
                                ))
                            .toList();
                        return FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(state.cityLat, state.cityLon),
                            initialZoom: 9.2,
                          ),
                          children: [
                            TileLayer(
                              urlTemplate:
                                  'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                              userAgentPackageName: 'scelta_medico_app.debug',
                            ),
                            MarkerLayer(markers: markers),
                            RichAttributionWidget(
                              attributions: [
                                TextSourceAttribution(
                                  'OpenStreetMap contributors',
                                  onTap: () => launchUrl(Uri.parse(
                                      'https://openstreetmap.org/copyright')),
                                ),
                              ],
                            ),
                          ],
                        );
                      }
                      return SizedBox.shrink();
                    },
                  )),
            ],
          ),
        ),
      ),
    );
  }

  List<DropdownMenuItem<String>> toDropdownMenu(List<DropdownItem> items) {
    return items.map<DropdownMenuItem<String>>((DropdownItem value) {
      return DropdownMenuItem<String>(
        value: value.value,
        child: Text(value.text),
      );
    }).toList();
  }
}

class DropdownItem {
  String text;
  String value;
  DropdownItem({
    required this.text,
    required this.value,
  });
}
