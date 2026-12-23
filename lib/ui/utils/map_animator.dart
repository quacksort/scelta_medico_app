import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Smoothly animates [MapController] center and zoom without extra packages.
class SmoothMapMover {
  SmoothMapMover({
    required this.vsync,
    required this.mapController,
  });

  final TickerProvider vsync;
  final MapController mapController;
  AnimationController? _controller;

  void animateTo(
    LatLng destCenter,
    double destZoom, {
    Duration duration = const Duration(milliseconds: 420),
    Curve curve = Curves.easeInOutCubic,
  }) {
    _controller?.stop();
    _controller?.dispose();

    final camera = mapController.camera;
    final latTween =
        Tween<double>(begin: camera.center.latitude, end: destCenter.latitude);
    final lonTween = Tween<double>(
        begin: camera.center.longitude, end: destCenter.longitude);
    final zoomTween = Tween<double>(begin: camera.zoom, end: destZoom);

    final ctrl = AnimationController(vsync: vsync, duration: duration);
    _controller = ctrl;

    final anim = CurvedAnimation(parent: ctrl, curve: curve);
    ctrl.addListener(() {
      mapController.move(
        LatLng(latTween.evaluate(anim), lonTween.evaluate(anim)),
        zoomTween.evaluate(anim),
      );
    });
    ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_controller == ctrl) {
          _controller = null;
        }
        ctrl.dispose();
      }
    });

    ctrl.forward();
  }

  void dispose() {
    _controller?.stop();
    _controller?.dispose();
    _controller = null;
  }
}
