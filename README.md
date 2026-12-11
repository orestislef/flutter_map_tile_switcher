# flutter_map_tile_switcher

A [flutter_map](https://pub.dev/packages/flutter_map) plugin that makes it dead simple to switch between map tile providers with **built-in caching** and **automatic dark mode** support.

## Heads up: OSM tiles need a CARTO API key

CARTO requires an API key on `basemaps.cartocdn.com`. Without one every tile comes back blank, with only **"API KEY REQUIRED"** written on it, so `MapTileType.osm` shows no map. Google and Satellite need no key. Getting one takes about a minute:

1. Get a free key at [carto.com/basemaps/apikey](https://carto.com/basemaps/apikey). No CARTO account needed.
2. Pass it to the layer:

```dart
MapTileLayer(
  mapType: MapTileType.osm,
  apiKey: 'YOUR_CARTO_KEY',
)
```

Or set it once at app startup and forget about it:

```dart
void main() {
  MapTileLayer.defaultApiKey = const String.fromEnvironment('CARTO_API_KEY');
  runApp(const MyApp());
}
```

```bash
flutter run --dart-define=CARTO_API_KEY=your_key_here
```

Free tier is 5 million tile requests per calendar month. Google and Satellite tiles are unaffected and ignore `apiKey`.

If blank tiles are already in the disk cache, clear them once after adding the key:

```dart
await TileCacheManager.clearCache();
```

## Features

- **3 map providers out of the box**: OpenStreetMap (CartoDB), Google Maps, Satellite (ArcGIS)
- **Automatic dark mode**: Detects your app's theme and applies the appropriate tile style
  - OSM: Switches between CartoDB light/dark themes. The light one is Voyager, or Positron if you prefer the gray map
  - Google Maps: Applies a color matrix filter for a proper dark appearance
  - Satellite: No change needed (it's satellite imagery)
- **Built-in caching**: Tiles are cached for 30 days by default (configurable). Disk on mobile and desktop, memory on web
- **Widget caching**: Previously built tile layers are cached in memory to avoid rebuilds
- **Locale-aware**: Google Maps tiles automatically use your app's locale for labels
- **Sharp Google tiles**: 512 px images on high density screens, same label size
- **CARTO API key**: The OSM tiles need one, Google and Satellite do not
- **Your own tile server**: Pass a `urlTemplate` and keep the cache and the dark mode
- **Cross-platform**: Android, iOS, Web, macOS, Windows, Linux

## Screenshots

| | Light | Dark |
|---|---|---|
| `google` | <img src="https://raw.githubusercontent.com/orestislef/flutter_map_tile_switcher/master/screenshots/google_light.webp" width="240" alt="Google tiles, light"> | <img src="https://raw.githubusercontent.com/orestislef/flutter_map_tile_switcher/master/screenshots/google_dark.webp" width="240" alt="Google tiles, dark"> |
| `satellite` | <img src="https://raw.githubusercontent.com/orestislef/flutter_map_tile_switcher/master/screenshots/satellite.webp" width="240" alt="Satellite tiles"> | Same in both |

`osm` shows CARTO Voyager in light and Dark Matter in dark, once a CARTO key is set.

## Getting Started

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  flutter_map_tile_switcher: ^0.2.0
```

Needs Flutter 3.47 or newer. The package is built on [material_ui](https://pub.dev/packages/material_ui), the Material library that replaced `package:flutter/material.dart`.

There is a runnable app in [example/](example), a full screen map with a switcher for the three tile types, a dark mode toggle, a button for the light OSM style and a clear cache button:

```bash
cd example
flutter run
```

To try it against your own tile server:

```bash
flutter run --dart-define=TILE_URL=https://tiles.example.com/{z}/{x}/{y}.png
```

## Usage

### Basic Usage

Just drop `MapTileLayer` into your `FlutterMap` children:

```dart
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_tile_switcher/flutter_map_tile_switcher.dart';
import 'package:latlong2/latlong.dart';

FlutterMap(
  options: MapOptions(
    initialCenter: LatLng(37.9838, 23.7275),
    initialZoom: 13,
  ),
  children: [
    MapTileLayer(mapType: MapTileType.osm),
  ],
)
```

### Switching Map Types

Use the `MapTileType` enum to switch providers:

```dart
MapTileType.osm       // OpenStreetMap via CartoDB (light/dark themes), or your own server
MapTileType.google    // Google Maps road map
MapTileType.satellite // Satellite imagery via ArcGIS
```

Build a simple map type selector:

```dart
class MapScreen extends StatefulWidget {
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapTileType _currentType = MapTileType.osm;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FlutterMap(
        options: MapOptions(
          initialCenter: LatLng(37.9838, 23.7275),
          initialZoom: 13,
        ),
        children: [
          MapTileLayer(mapType: _currentType),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          setState(() {
            // Cycle through map types
            final types = MapTileType.values;
            final nextIndex = (types.indexOf(_currentType) + 1) % types.length;
            _currentType = types[nextIndex];
          });
        },
        child: Icon(Icons.layers),
      ),
    );
  }
}
```

### API Key

`apiKey` is only used by `MapTileType.osm`, and the OSM tiles need it to show a map. Per-layer value wins, otherwise it falls back to `MapTileLayer.defaultApiKey`. An empty string counts as no key, so a missing `--dart-define` does not throw, you get the blank "API KEY REQUIRED" tiles.

```dart
// Per layer
MapTileLayer(mapType: MapTileType.osm, apiKey: 'YOUR_CARTO_KEY')

// Global default, set once in main()
MapTileLayer.defaultApiKey = 'YOUR_CARTO_KEY';
```

Do not hardcode the key in source you push to a public repo. Use `--dart-define` or pull it from your remote config.

### Light Style of OSM

In light mode `MapTileType.osm` shows CARTO Voyager, with coloured main roads and street names that are easy to read. Up to 0.1.1 it showed CARTO Positron (`light_all`), a pale gray map meant to sit under other data. Positron is still there:

```dart
// Voyager (default)
MapTileLayer(mapType: MapTileType.osm)

// The gray map of 0.1.x
MapTileLayer(
  mapType: MapTileType.osm,
  cartoLightStyle: CartoLightStyle.positron,
)
```

Dark mode uses CARTO `dark_all` with either value.

### Google Tiles on High Density Screens

On a screen with a device pixel ratio of 1.5 or more, `MapTileType.google` asks for `scale=2` tiles: 512 px images drawn in the same 256 px tile. Labels keep their size and are no longer stretched. Screens below 1.5 keep the 256 px images. There is nothing to set, the layer reads the pixel ratio from `MediaQuery`.

### Your Own Tile Server

If you run a raster tile server, pass its url template and `MapTileType.osm` loads it instead of the CARTO tiles:

```dart
MapTileLayer(
  mapType: MapTileType.osm,
  urlTemplate: 'https://{s}.tiles.example.com/{z}/{x}/{y}.png',
  subdomains: const ['a', 'b'],  // only needed when the template has {s}
  maxNativeZoom: 18,             // deepest zoom the server has (default 19)
)
```

The tiles are expected to be 256 px and in a light style. They are cached like the built-in sources, and in dark mode they get the same colour filter the Google tiles get. `apiKey` and `cartoLightStyle` are not used with a template. An empty string counts as no template, so a missing `--dart-define` falls back to CARTO. Google and Satellite ignore `urlTemplate`, a type switcher keeps working with it set.

Past `maxNativeZoom` the map keeps showing the deepest tiles scaled up instead of asking for ones that do not exist.

If your server has its own dark style, pick the template yourself and switch the filter off with `isDarkMode: false`:

```dart
final dark = Theme.of(context).brightness == Brightness.dark;

MapTileLayer(
  mapType: MapTileType.osm,
  urlTemplate: dark
      ? 'https://tiles.example.com/dark/{z}/{x}/{y}.png'
      : 'https://tiles.example.com/light/{z}/{x}/{y}.png',
  isDarkMode: false,
)
```

Read the usage policy of a tile server you do not run before pointing an app at it.

### Dark Mode

Dark mode is **automatic**, it reads the brightness of material_ui's `Theme` (the one `MaterialApp` from `package:material_ui/material_ui.dart` puts above your screens). You can also force it:

```dart
// Auto-detect from theme (default)
MapTileLayer(mapType: MapTileType.osm)

// Force dark mode
MapTileLayer(mapType: MapTileType.google, isDarkMode: true)

// Force light mode
MapTileLayer(mapType: MapTileType.google, isDarkMode: false)
```

If your app is still on `package:flutter/material.dart`, its `Theme` is a different one that this package does not see. Pass `isDarkMode` yourself, or stay on 0.0.x until the app moves to material_ui:

```dart
MapTileLayer(
  mapType: MapTileType.osm,
  isDarkMode: Theme.of(context).brightness == Brightness.dark,
)
```

### Custom Options

```dart
MapTileLayer(
  mapType: MapTileType.google,
  languageCode: 'el',          // Greek labels
  countryCode: 'GR',           // Greece region bias
  userAgentPackageName: 'com.example.myapp',
  keepBuffer: 8,               // More tile buffer (default 5)
)
```

### Cache Management

```dart
// Change cache duration (before building any MapTileLayer)
TileCacheManager.setCacheMaxAge(Duration(days: 7));

// Clear all cached tiles
await TileCacheManager.clearCache();

// Check current cache max age
final maxAge = TileCacheManager.cacheMaxAge;

// true on web, false everywhere else
final inMemory = TileCacheManager.isInMemory;
```

Where tiles actually land depends on the platform:

| Platform | Store | Survives a restart |
|----------|-------|--------------------|
| Android, iOS, Windows, macOS, Linux | Disk, in a `MapTiles` folder under the temp directory | Yes |
| Web | Memory, 32 MB LRU for the lifetime of the tab | No |

There is no temp directory to write to in a browser, so web falls back to an
in-memory store. Panning back over ground you have already seen stays instant,
but a page reload starts cold. The browser's own HTTP cache still works on top
of that.

### Persisting Map Type Selection

Use `MapTileType.fromId()` or `MapTileType.fromName()` to restore from storage:

```dart
// Save
final prefs = await SharedPreferences.getInstance();
await prefs.setInt('mapType', currentType.id);

// Restore
final savedId = prefs.getInt('mapType') ?? MapTileType.google.id;
final mapType = MapTileType.fromId(savedId);
```

## All Parameters

| Parameter | Type | Default | Description |
|-----------|------|---------|-------------|
| `mapType` | `MapTileType` | **required** | Which tile provider to use |
| `isDarkMode` | `bool?` | `null` (auto) | Force dark/light mode, or auto-detect from theme |
| `languageCode` | `String?` | `null` (auto) | Language for map labels (Google Maps) |
| `countryCode` | `String?` | `null` (auto) | Country for region bias (Google Maps) |
| `userAgentPackageName` | `String?` | `'flutter_map_tile_switcher'` | User-Agent for tile requests |
| `apiKey` | `String?` | `null` (falls back to `MapTileLayer.defaultApiKey`) | CARTO API key, needed for the OSM tiles to show a map |
| `keepBuffer` | `int` | `5` | Tile buffer size around visible area |
| `cartoLightStyle` | `CartoLightStyle` | `CartoLightStyle.voyager` | Light style of OSM tiles, `voyager` or `positron` |
| `urlTemplate` | `String?` | `null` (CARTO) | Url template of your own raster tile server, replaces the OSM source |
| `subdomains` | `List<String>` | `['a', 'b', 'c']` | Values for `{s}` in `urlTemplate` |
| `maxNativeZoom` | `int` | `19` | Deepest zoom the `urlTemplate` server has tiles for |

## License

MIT License - see [LICENSE](LICENSE) for details.
