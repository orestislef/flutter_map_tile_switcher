import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_cache/flutter_map_cache.dart';
import 'package:material_ui/material_ui.dart';

import 'map_tile_type.dart';
import 'tile_cache_manager.dart';

/// A drop-in [TileLayer] widget for [FlutterMap] that supports multiple
/// map providers, built-in file caching, and automatic dark mode.
///
/// Simply add it as a child of [FlutterMap]:
///
/// ```dart
/// FlutterMap(
///   options: MapOptions(...),
///   children: [
///     MapTileLayer(mapType: MapTileType.osm),
///   ],
/// )
/// ```
///
/// ## Features
/// - **3 map providers**: OpenStreetMap (CartoDB), Google Maps, Satellite (ArcGIS)
/// - **Automatic dark mode**: Detects theme brightness and applies appropriate
///   tile styles or color filters
/// - **Built-in caching**: Tiles are cached with a configurable max age
///   (default 30 days), to disk on mobile and desktop, in memory on web
/// - **Widget caching**: Previously built tile layers are cached in memory to
///   avoid unnecessary rebuilds
/// - **Locale-aware**: Google Maps tiles use the device locale for labels
/// - **Sharp Google tiles**: 512 px images on high density screens
/// - **CARTO API key**: The OSM tiles need one to show a map
/// - **Your own tile server**: [urlTemplate] replaces the CARTO source of
///   [MapTileType.osm], with the same cache and dark mode
class MapTileLayer extends StatelessWidget {
  /// The device pixel ratio from which [MapTileType.google] asks for double
  /// resolution tiles.
  static const double highDensityPixelRatio = 1.5;

  /// The colour matrix that turns a light map into a dark one. Used in dark
  /// mode on [MapTileType.google] and on tiles loaded from [urlTemplate].
  @visibleForTesting
  static const ColorFilter darkFilter = ColorFilter.matrix(<double>[
    -0.2,
    -0.5,
    -0.3,
    0,
    255,
    -0.3,
    -0.5,
    -0.2,
    0,
    255,
    -0.3,
    -0.2,
    -0.5,
    0,
    255,
    0,
    0,
    0,
    1,
    0,
  ]);

  /// Fallback API key used when [apiKey] is not passed to the constructor.
  ///
  /// Set it once during app startup so you do not have to repeat the key at
  /// every call site:
  ///
  /// ```dart
  /// void main() {
  ///   MapTileLayer.defaultApiKey = const String.fromEnvironment('CARTO_API_KEY');
  ///   runApp(const MyApp());
  /// }
  /// ```
  ///
  /// Prefer `--dart-define` or remote config over hardcoding the key in source.
  static String? defaultApiKey;

  /// The map tile provider to use.
  final MapTileType mapType;

  /// Whether to use dark mode tiles.
  ///
  /// If `null` (default), automatically detected from
  /// [Theme.of(context).brightness], the `Theme` of material_ui. An app still
  /// on `package:flutter/material.dart` has a different `Theme` that is not
  /// read here, so it should pass this itself.
  final bool? isDarkMode;

  /// Language code for map labels (e.g. `'en'`, `'el'`, `'de'`).
  ///
  /// If `null` (default), automatically detected from [Localizations.localeOf(context)].
  /// Currently only affects Google Maps tiles.
  final String? languageCode;

  /// Country code for map region bias (e.g. `'US'`, `'GR'`, `'DE'`).
  ///
  /// If `null` (default), automatically detected from [Localizations.localeOf(context)].
  /// Currently only affects Google Maps tiles.
  final String? countryCode;

  /// Package name used as the User-Agent for tile requests.
  ///
  /// If `null`, defaults to `'flutter_map_tile_switcher'`.
  /// Recommended to set this to your app's package name.
  final String? userAgentPackageName;

  /// Optional CARTO API key for [MapTileType.osm] tiles.
  ///
  /// CARTO requires a key: without one every tile comes back blank with only
  /// "API KEY REQUIRED" written on it. Get a free key at
  /// https://carto.com/basemaps/apikey and pass it here. Free up to 5
  /// million tile requests per calendar month.
  ///
  /// The key is appended to the tile URL as `key`.
  ///
  /// Falls back to [defaultApiKey] when `null`. An empty string is treated the
  /// same as `null`, so a missing key does not throw.
  ///
  /// [MapTileType.google] and [MapTileType.satellite] ignore this value, they
  /// use endpoints that take no key.
  final String? apiKey;

  /// Number of tiles to keep in the buffer around the visible area.
  /// Higher values use more memory but reduce flashing when panning.
  /// Defaults to `5`.
  final int keepBuffer;

  /// The CARTO style [MapTileType.osm] shows in light mode.
  ///
  /// Defaults to [CartoLightStyle.voyager]. Pass [CartoLightStyle.positron]
  /// for the gray `light_all` tiles that were the only light style before
  /// 0.2.0. Dark mode always uses `dark_all`, and [MapTileType.google] and
  /// [MapTileType.satellite] ignore this value.
  final CartoLightStyle cartoLightStyle;

  /// Url template of your own raster tile server, used by [MapTileType.osm]
  /// instead of the CARTO tiles.
  ///
  /// A flutter_map template with `{z}`, `{x}`, `{y}` and optionally `{s}`,
  /// for example `https://tiles.example.com/{z}/{x}/{y}.png`. The tiles are
  /// expected to be 256 px and in a light style. They go through the same
  /// cache as the built-in sources, and in dark mode they get the colour
  /// filter [MapTileType.google] gets.
  ///
  /// With a template set, [apiKey] and [cartoLightStyle] are not used. `null`
  /// (default) and an empty string both mean the CARTO tiles.
  /// [MapTileType.google] and [MapTileType.satellite] ignore this value.
  final String? urlTemplate;

  /// The values `{s}` in [urlTemplate] rotates through.
  ///
  /// Only used with [urlTemplate], and only when the template has `{s}`.
  /// Defaults to `['a', 'b', 'c']`.
  final List<String> subdomains;

  /// The deepest zoom level the [urlTemplate] server has tiles for.
  ///
  /// Only used with [urlTemplate]. Zoomed in past it, the map keeps showing
  /// the tiles of this level scaled up instead of asking for tiles that do
  /// not exist. Defaults to `19`.
  final int maxNativeZoom;

  /// Creates a [MapTileLayer] widget.
  ///
  /// [mapType] is required and determines which tile provider to use.
  /// All other parameters are optional with sensible defaults.
  const MapTileLayer({
    super.key,
    required this.mapType,
    this.isDarkMode,
    this.languageCode,
    this.countryCode,
    this.userAgentPackageName,
    this.apiKey,
    this.keepBuffer = 5,
    this.cartoLightStyle = CartoLightStyle.voyager,
    this.urlTemplate,
    this.subdomains = const ['a', 'b', 'c'],
    this.maxNativeZoom = 19,
  });

  /// Resolves the key to actually use: the one passed to the constructor,
  /// then [defaultApiKey], then nothing. An empty string counts as nothing so
  /// a missing `--dart-define` falls back to the keyless url instead of
  /// sending `key=` with no value.
  @visibleForTesting
  static String? resolveApiKey(String? apiKey) {
    final key = apiKey ?? defaultApiKey;
    return (key != null && key.isNotEmpty) ? key : null;
  }

  /// Resolves the template to actually use for [MapTileType.osm]: the one
  /// passed to the constructor, or nothing. An empty string counts as
  /// nothing so a missing `--dart-define` falls back to the CARTO tiles.
  @visibleForTesting
  static String? resolveUrlTemplate(String? urlTemplate) =>
      (urlTemplate != null && urlTemplate.isNotEmpty) ? urlTemplate : null;

  /// The scale [MapTileType.google] tiles are requested at for a screen with
  /// this [devicePixelRatio]: `2` from [highDensityPixelRatio] up, else `1`.
  @visibleForTesting
  static int googleTileScale(double devicePixelRatio) =>
      devicePixelRatio >= highDensityPixelRatio ? 2 : 1;

  /// Builds the url template for [MapTileType.google].
  ///
  /// With a [scale] of `2` the server answers with 512 px images of the same
  /// 256 px tile, so labels stay the same size and get sharper. The scale is
  /// part of the url, so the tile cache keeps the two sizes apart.
  @visibleForTesting
  static String googleTileUrl({required int scale}) {
    const base =
        'https://mt{s}.google.com/vt/lyrs=m&hl={hl}&gl={gl}&x={x}&y={y}&z={z}';
    return scale == 2 ? '$base&scale=2' : base;
  }

  /// Builds the CARTO url template and its placeholder values for
  /// [MapTileType.osm]. [apiKey] must already be normalized by
  /// [resolveApiKey]. [lightStyle] picks the style of the light tiles, dark
  /// mode always gets `dark_all`.
  @visibleForTesting
  static (String, Map<String, String>) osmTileUrl({
    required bool darkMode,
    required String? apiKey,
    CartoLightStyle lightStyle = CartoLightStyle.voyager,
  }) {
    const base =
        'https://{s}.basemaps.cartocdn.com/{style}/{z}/{x}/{y}{scale}.png';
    return (
      apiKey == null ? base : '$base?key={apiKey}',
      {
        'style': darkMode ? 'dark_all' : lightStyle.path,
        'scale': '@2x',
        'apiKey': ?apiKey,
      },
    );
  }

  /// The widget cache key of a layer built with these settings. Every
  /// setting that ends up in the built `TileLayer` is part of it, so two
  /// layers only share a cached widget when they would build the same one.
  /// Only the hashes of [apiKey] and [urlTemplate] go in, so a key cannot
  /// leak through debug output.
  @visibleForTesting
  static String cacheKeyFor({
    required MapTileType mapType,
    required bool darkMode,
    required String lang,
    required String country,
    required String packageName,
    required int keepBuffer,
    required String? apiKey,
    int tileScale = 1,
    CartoLightStyle lightStyle = CartoLightStyle.voyager,
    String? urlTemplate,
    List<String> subdomains = const ['a', 'b', 'c'],
    int maxNativeZoom = 19,
  }) =>
      '${mapType}_${darkMode}_${lang}_${country}_${packageName}_'
      '${keepBuffer}_${apiKey?.hashCode ?? 0}_${tileScale}_'
      '${lightStyle.name}_${urlTemplate?.hashCode ?? 0}_'
      '${subdomains.join(',')}_$maxNativeZoom';

  @override
  Widget build(BuildContext context) {
    final darkMode =
        isDarkMode ?? Theme.of(context).brightness == Brightness.dark;
    final lang = languageCode ?? Localizations.localeOf(context).languageCode;
    final country =
        countryCode ?? Localizations.localeOf(context).countryCode ?? 'US';
    final packageName = userAgentPackageName ?? 'flutter_map_tile_switcher';

    final key = resolveApiKey(apiKey);
    final customUrl = resolveUrlTemplate(urlTemplate);
    // Only Google has a scale to pick. The other types stay on 1 so a change
    // of screen does not rebuild them.
    final tileScale = mapType == MapTileType.google
        ? googleTileScale(MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0)
        : 1;

    final cacheKey = cacheKeyFor(
      mapType: mapType,
      darkMode: darkMode,
      lang: lang,
      country: country,
      packageName: packageName,
      keepBuffer: keepBuffer,
      apiKey: key,
      tileScale: tileScale,
      lightStyle: cartoLightStyle,
      urlTemplate: customUrl,
      subdomains: subdomains,
      maxNativeZoom: maxNativeZoom,
    );
    if (MapTileLayerCache.has(cacheKey)) {
      return MapTileLayerCache.get(cacheKey) as Widget;
    }

    final widget = _buildFutureLayer(
      darkMode,
      lang,
      country,
      packageName,
      key,
      customUrl,
      tileScale,
    );
    MapTileLayerCache.set(cacheKey, widget);
    return widget;
  }

  Widget _buildFutureLayer(
    bool darkMode,
    String lang,
    String country,
    String packageName,
    String? key,
    String? customUrl,
    int tileScale,
  ) {
    return FutureBuilder<CacheStore>(
      future: TileCacheManager.initCacheStore(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(color: Colors.transparent);
        }
        if (snapshot.hasError) {
          return _buildTileLayer(
            darkMode: darkMode,
            lang: lang,
            country: country,
            packageName: packageName,
            key: key,
            customUrl: customUrl,
            tileScale: tileScale,
            cacheStore: null,
          );
        }
        return _buildTileLayer(
          darkMode: darkMode,
          lang: lang,
          country: country,
          packageName: packageName,
          key: key,
          customUrl: customUrl,
          tileScale: tileScale,
          cacheStore: snapshot.data!,
        );
      },
    );
  }

  /// Wraps the cache store in a tile provider, honouring
  /// [TileCacheManager.cacheMaxAge]. Returns `null` when the store failed to
  /// initialize, which makes flutter_map fall back to uncached tiles.
  TileProvider? _tileProvider(CacheStore? cacheStore) {
    if (cacheStore == null) return null;
    return CachedTileProvider(
      store: cacheStore,
      cachePolicy: CachePolicy.forceCache,
      maxStale: TileCacheManager.cacheMaxAge,
    );
  }

  Widget _buildTileLayer({
    required bool darkMode,
    required String lang,
    required String country,
    required String packageName,
    required String? key,
    required String? customUrl,
    required int tileScale,
    required CacheStore? cacheStore,
  }) {
    TileLayer tileLayer;

    switch (mapType) {
      case MapTileType.osm when customUrl != null:
        tileLayer = TileLayer(
          urlTemplate: customUrl,
          subdomains: subdomains,
          maxNativeZoom: maxNativeZoom,
          userAgentPackageName: packageName,
          tileProvider: _tileProvider(cacheStore),
          keepBuffer: keepBuffer,
        );
        if (darkMode) return _darkened(tileLayer);
        break;

      case MapTileType.osm:
        final (url, options) = osmTileUrl(
          darkMode: darkMode,
          apiKey: key,
          lightStyle: cartoLightStyle,
        );
        tileLayer = TileLayer(
          urlTemplate: url,
          subdomains: const ['a', 'b', 'c', 'd'],
          additionalOptions: options,
          userAgentPackageName: packageName,
          tileProvider: _tileProvider(cacheStore),
          keepBuffer: keepBuffer,
        );
        break;

      case MapTileType.google:
        tileLayer = TileLayer(
          // No retinaMode here. The 512 px image of scale 2 is drawn in the
          // same 256 px tile, flutter_map must not halve the tile on top.
          urlTemplate: googleTileUrl(scale: tileScale),
          subdomains: const ['0', '1', '2', '3'],
          additionalOptions: {'hl': lang, 'gl': country},
          userAgentPackageName: packageName,
          tileProvider: _tileProvider(cacheStore),
          keepBuffer: keepBuffer,
        );
        if (darkMode) return _darkened(tileLayer);
        break;

      case MapTileType.satellite:
        tileLayer = TileLayer(
          urlTemplate: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
          userAgentPackageName: packageName,
          tileProvider: _tileProvider(cacheStore),
          keepBuffer: keepBuffer,
        );
        break;
    }

    return RepaintBoundary(child: tileLayer);
  }

  /// Puts [darkFilter] over a layer of light tiles.
  Widget _darkened(TileLayer tileLayer) => RepaintBoundary(
    child: ColorFiltered(colorFilter: darkFilter, child: tileLayer),
  );
}
