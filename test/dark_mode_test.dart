import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cache/flutter_map_cache.dart';
import 'package:flutter_map_tile_switcher/flutter_map_tile_switcher.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

const _pathProvider = MethodChannel('plugins.flutter.io/path_provider');

/// What the layer built: the flutter_map [TileLayer] and whether the dark
/// colour filter sits above it.
typedef _Built = ({TileLayer layer, bool darkFilter});

/// Builds [layer] in a material_ui [MaterialApp] with [theme], with nothing
/// from `package:flutter/material.dart` anywhere in the tree, and reports
/// what it built.
Future<_Built> _build(
  WidgetTester tester,
  ThemeData theme,
  MapTileLayer layer, {
  double? devicePixelRatio,
}) async {
  if (devicePixelRatio != null) {
    tester.view.devicePixelRatio = devicePixelRatio;
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: FlutterMap(
        options: const MapOptions(
          initialCenter: LatLng(37.9838, 23.7275),
          initialZoom: 13,
        ),
        children: [layer],
      ),
    ),
  );
  // Let the tile store future settle so the TileLayer is built.
  await tester.pump();
  await tester.pump();

  // Every widget called Theme in the tree is material_ui's, so the only
  // brightness the layer could have read is the one of this ThemeData.
  final themes = tester.allWidgets
      .where((w) => w.runtimeType.toString() == 'Theme')
      .toList();
  expect(themes, isNotEmpty);
  expect(themes.every((w) => w is Theme), isTrue);

  final built = (
    layer: tester.widget<TileLayer>(find.byType(TileLayer)),
    darkFilter: find
        .ancestor(
          of: find.byType(TileLayer),
          matching: find.byType(ColorFiltered),
        )
        .evaluate()
        .isNotEmpty,
  );

  // The tiles started loading. Take the map down and let their timers run
  // out so the test ends clean.
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
  return built;
}

void main() {
  late Directory tempDir;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    // path_provider has no platform side in tests. Hand it a temp folder so
    // the tile store comes up the way it does in an app.
    tempDir = Directory.systemTemp.createTempSync('tile_switcher_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, (call) async => tempDir.path);
  });

  tearDownAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProvider, null);
    tempDir.deleteSync(recursive: true);
  });

  setUp(MapTileLayerCache.clear);

  final dark = ThemeData(brightness: Brightness.dark);
  final light = ThemeData(brightness: Brightness.light);

  group('dark mode from the material_ui Theme', () {
    testWidgets('a dark ThemeData gets the dark OSM tiles', (tester) async {
      final built = await _build(
        tester,
        dark,
        const MapTileLayer(mapType: MapTileType.osm),
      );
      expect(built.layer.additionalOptions['style'], 'dark_all');
    });

    testWidgets('a light ThemeData gets the light OSM tiles', (tester) async {
      final built = await _build(
        tester,
        light,
        const MapTileLayer(mapType: MapTileType.osm),
      );
      expect(built.layer.additionalOptions['style'], 'rastertiles/voyager');
    });

    testWidgets('a dark ThemeData puts the dark filter on Google tiles', (
      tester,
    ) async {
      final built = await _build(
        tester,
        dark,
        const MapTileLayer(mapType: MapTileType.google),
      );
      expect(built.darkFilter, isTrue);
    });

    testWidgets('a light ThemeData leaves Google tiles as they are', (
      tester,
    ) async {
      final built = await _build(
        tester,
        light,
        const MapTileLayer(mapType: MapTileType.google),
      );
      expect(built.darkFilter, isFalse);
    });

    testWidgets('isDarkMode still wins over the theme', (tester) async {
      final built = await _build(
        tester,
        dark,
        const MapTileLayer(mapType: MapTileType.osm, isDarkMode: false),
      );
      expect(built.layer.additionalOptions['style'], 'rastertiles/voyager');
    });
  });

  group('cartoLightStyle', () {
    testWidgets('positron gets the light_all tiles', (tester) async {
      final built = await _build(
        tester,
        light,
        const MapTileLayer(
          mapType: MapTileType.osm,
          cartoLightStyle: CartoLightStyle.positron,
        ),
      );
      expect(built.layer.additionalOptions['style'], 'light_all');
    });

    testWidgets('dark mode keeps dark_all whatever the light style', (
      tester,
    ) async {
      final built = await _build(
        tester,
        dark,
        const MapTileLayer(
          mapType: MapTileType.osm,
          cartoLightStyle: CartoLightStyle.positron,
        ),
      );
      expect(built.layer.additionalOptions['style'], 'dark_all');
      expect(built.darkFilter, isFalse);
    });
  });

  group('google tile scale', () {
    const google = MapTileLayer(mapType: MapTileType.google);

    testWidgets('a high density screen asks for scale 2', (tester) async {
      final built = await _build(tester, light, google, devicePixelRatio: 2.5);
      expect(built.layer.urlTemplate, endsWith('&scale=2'));
    });

    testWidgets('a pixel ratio of 1.5 is already high density', (tester) async {
      final built = await _build(tester, light, google, devicePixelRatio: 1.5);
      expect(built.layer.urlTemplate, endsWith('&scale=2'));
    });

    testWidgets('a low density screen keeps the 256 px images', (tester) async {
      final built = await _build(tester, light, google, devicePixelRatio: 1);
      expect(built.layer.urlTemplate, isNot(contains('scale')));
    });

    testWidgets('scale 2 is drawn in the same 256 px tile, once', (
      tester,
    ) async {
      final built = await _build(tester, light, google, devicePixelRatio: 3);
      // The bigger image is the only retina step. flutter_map's own retina
      // mode would halve the tile and shift the zoom on top of it.
      expect(built.layer.tileDimension, 256);
      expect(built.layer.zoomOffset, 0);
      expect(built.layer.resolvedRetinaMode, RetinaMode.disabled);
    });

    testWidgets('the other types do not get a scale', (tester) async {
      for (final type in [MapTileType.osm, MapTileType.satellite]) {
        final built = await _build(
          tester,
          light,
          MapTileLayer(mapType: type),
          devicePixelRatio: 3,
        );
        expect(built.layer.urlTemplate, isNot(contains('scale=2')));
      }
    });
  });

  group('urlTemplate', () {
    const template = 'https://{s}.tiles.example.com/{z}/{x}/{y}.png';

    testWidgets('replaces the CARTO tiles of osm', (tester) async {
      final built = await _build(
        tester,
        light,
        const MapTileLayer(
          mapType: MapTileType.osm,
          urlTemplate: template,
          subdomains: ['t1', 't2'],
          maxNativeZoom: 17,
          keepBuffer: 3,
        ),
      );
      expect(built.layer.urlTemplate, template);
      expect(built.layer.subdomains, ['t1', 't2']);
      expect(built.layer.maxNativeZoom, 17);
      expect(built.layer.keepBuffer, 3);
      expect(built.layer.tileDimension, 256);
      expect(built.darkFilter, isFalse);
    });

    testWidgets('goes through the tile cache', (tester) async {
      final built = await _build(
        tester,
        light,
        const MapTileLayer(mapType: MapTileType.osm, urlTemplate: template),
      );
      expect(built.layer.tileProvider, isA<CachedTileProvider>());
    });

    testWidgets('gets the dark filter in dark mode', (tester) async {
      final built = await _build(
        tester,
        dark,
        const MapTileLayer(mapType: MapTileType.osm, urlTemplate: template),
      );
      expect(built.layer.urlTemplate, template);
      expect(built.darkFilter, isTrue);
    });

    testWidgets('an empty template falls back to CARTO', (tester) async {
      final built = await _build(
        tester,
        light,
        const MapTileLayer(mapType: MapTileType.osm, urlTemplate: ''),
      );
      expect(built.layer.urlTemplate, contains('basemaps.cartocdn.com'));
    });

    testWidgets('google and satellite ignore it', (tester) async {
      for (final type in [MapTileType.google, MapTileType.satellite]) {
        final built = await _build(
          tester,
          light,
          MapTileLayer(mapType: type, urlTemplate: template),
        );
        expect(built.layer.urlTemplate, isNot(template));
      }
    });
  });
}
