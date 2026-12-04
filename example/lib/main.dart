import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_tile_switcher/flutter_map_tile_switcher.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

/// Optional CARTO API key. Without it the OSM tiles come back with an
/// "API KEY REQUIRED" watermark. Free key: https://carto.com/basemaps/apikey
///
/// Run with:
///   flutter run --dart-define=CARTO_API_KEY=your_key_here
const cartoApiKey = String.fromEnvironment('CARTO_API_KEY');

void main() {
  // Empty string is treated as "no key", so this is safe to leave in.
  MapTileLayer.defaultApiKey = cartoApiKey;
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  /// Null follows the system theme until the user taps the toggle.
  bool? _dark;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tile Switcher Example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.teal),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.teal,
        brightness: Brightness.dark,
      ),
      themeMode: switch (_dark) {
        null => ThemeMode.system,
        true => ThemeMode.dark,
        false => ThemeMode.light,
      },
      home: MapScreen(onThemeToggle: (dark) => setState(() => _dark = dark)),
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key, required this.onThemeToggle});

  /// Called with the brightness the app should switch to.
  final ValueChanged<bool> onThemeToggle;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _athens = LatLng(37.9838, 23.7275);

  MapTileType _type = MapTileType.osm;

  Future<void> _clearCache() async {
    await TileCacheManager.clearCache();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        content: Text(
          TileCacheManager.isInMemory
              ? 'Memory tile cache cleared'
              : 'Disk tile cache cleared',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Satellite imagery is dark in both themes, so it gets light icons.
      value: dark || _type == MapTileType.satellite
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(
          children: [
            FlutterMap(
              options: const MapOptions(
                initialCenter: _athens,
                initialZoom: 13,
              ),
              children: [
                // No isDarkMode here, the layer follows the app theme.
                MapTileLayer(
                  mapType: _type,
                  userAgentPackageName:
                      'gr.orestislef.flutter_map_tile_switcher_example',
                ),
                SimpleAttributionLayer.singleLink(
                  text: switch (_type) {
                    MapTileType.osm => '© OpenStreetMap contributors © CARTO',
                    MapTileType.google => '© Google',
                    MapTileType.satellite => '© Esri',
                  },
                ),
              ],
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    _TypeSwitcher(
                      selected: _type,
                      onChanged: (type) => setState(() => _type = type),
                    ),
                    const Spacer(),
                    Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        // Leaves the attribution line readable.
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 12,
                          children: [
                            FloatingActionButton.small(
                              heroTag: 'theme',
                              tooltip: dark ? 'Light tiles' : 'Dark tiles',
                              onPressed: () => widget.onThemeToggle(!dark),
                              child: Icon(
                                dark ? Icons.light_mode : Icons.dark_mode,
                              ),
                            ),
                            FloatingActionButton.small(
                              heroTag: 'cache',
                              tooltip: 'Clear tile cache',
                              onPressed: _clearCache,
                              child: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The switcher floating over the map, one segment per [MapTileType].
class _TypeSwitcher extends StatelessWidget {
  const _TypeSwitcher({required this.selected, required this.onChanged});

  final MapTileType selected;
  final ValueChanged<MapTileType> onChanged;

  static const _labels = {
    MapTileType.osm: ('OSM', Icons.map_outlined),
    MapTileType.google: ('Google', Icons.public),
    MapTileType.satellite: ('Satellite', Icons.satellite_alt_outlined),
  };

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Material(
      elevation: 3,
      color: colors.surface,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: SegmentedButton<MapTileType>(
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          side: BorderSide.none,
          selectedBackgroundColor: colors.primary,
          selectedForegroundColor: colors.onPrimary,
        ),
        segments: [
          for (final type in MapTileType.values)
            ButtonSegment(
              value: type,
              icon: Icon(_labels[type]!.$2),
              label: Text(_labels[type]!.$1),
            ),
        ],
        selected: {selected},
        onSelectionChanged: (selection) => onChanged(selection.first),
      ),
    );
  }
}
