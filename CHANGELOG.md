## 0.2.0

**The light `osm` tiles look different.** `MapTileType.osm` in light mode now
shows CARTO Voyager (`rastertiles/voyager`) instead of Positron (`light_all`).
Voyager has coloured main roads and darker street names, Positron is the pale
gray map. To keep the old look:

```dart
MapTileLayer(
  mapType: MapTileType.osm,
  cartoLightStyle: CartoLightStyle.positron,
)
```

* New `cartoLightStyle` on `MapTileLayer`, `CartoLightStyle.voyager` (default)
  or `CartoLightStyle.positron`. Dark mode still uses `dark_all`
* Google tiles are requested with `scale=2` when the device pixel ratio is 1.5
  or more. The server sends 512 px images for the same 256 px tile, so labels
  keep their size and are sharp instead of stretched. Lower density screens
  keep the 256 px images
* The Google url no longer pins a map version (`lyrs=m@221097000` is now
  `lyrs=m`). The server sent the same tiles either way
* New `urlTemplate` on `MapTileLayer` for your own raster tile server, with
  `subdomains` and `maxNativeZoom`. It replaces the CARTO source of
  `MapTileType.osm`, tiles are cached the same way and get the dark colour
  filter in dark mode. Google and Satellite ignore it
* Tile scale, light style and url template are part of the widget cache key
* The example has a button for the light style and takes a `TILE_URL`
  dart-define
* Without a CARTO key the `osm` tiles now come back blank, with only "API KEY
  REQUIRED" on them. They used to load with that text over the map. The docs
  say so now: `osm` needs a key, Google and Satellite do not
* The Google and Satellite layers send `userAgentPackageName` in the
  User-Agent header. Google had it in the url options, where nothing used it
* README: screenshots of Google and Satellite in light and dark
* The map type ids (`osm` 0, `google` 1, `satellite` -1) are unchanged

The tile urls of light `osm` and of `google` changed, so those tiles download
once more and the old ones stay in the disk cache until they expire. Call
`TileCacheManager.clearCache()` once if you want the space back sooner.

## 0.1.1

* Dependencies on their latest versions: flutter_map 8.4.0, material_ui 1.12.0,
  dio_cache_interceptor 4.1.0, http_cache_file_store 3.1.0
* http_cache_file_store 3 writes a new file format, so tiles cached on disk by
  an older version are dropped once and download again. It also removes tiles
  older than the cache max age on its own, about once a day
* The example is now a runnable app (Android and web). Full screen map of
  Athens with a segmented switcher for the three tile types, a light/dark
  toggle and a clear cache button
* Added a screenshot to the pub.dev page
* No change in behaviour or API

Nothing to change on your side.

## 0.1.0

**Breaking for apps still on `package:flutter/material.dart`.** Flutter 3.47
deprecated the framework's own Material library in favour of the
[material_ui](https://pub.dev/packages/material_ui) package, and the two have
separate `Theme` types. The package now uses material_ui, so the automatic dark
mode reads material_ui's `Theme.of(context).brightness`. In an app that moved
to material_ui the right tiles now come up without any bridge. In an app still
on the old Material the layer no longer sees the app's theme and always
picks the light tiles.

* `lib/` and the example import `package:material_ui/material_ui.dart` instead
  of `package:flutter/material.dart`, and the example runs on material_ui's
  `MaterialApp`
* Needs Dart 3.13 and Flutter 3.47 or newer
* Dependencies on their latest versions
* No other change in behaviour or API

If your app is still on `package:flutter/material.dart`, either stay on 0.0.x
or pass the brightness yourself:

```dart
MapTileLayer(
  mapType: MapTileType.osm,
  isDarkMode: Theme.of(context).brightness == Brightness.dark,
)
```

## 0.0.6

* License holder name updated

Nothing to change on your side.

## 0.0.5

* Fix: two `MapTileLayer`s with the same map type, theme and language shared
  one cached widget even when their `keepBuffer` or `userAgentPackageName`
  differed, so the second one quietly got the first one's settings. Both are
  now part of the widget cache key (`MapTileLayer.cacheKeyFor`)

Nothing to change on your side.

## 0.0.4

Web works now. The README always claimed it did, but `tile_cache_manager.dart`
imported `dart:io`, so pub.dev correctly refused to tag the package as
web compatible.

* Tile store is now picked with a conditional import. Disk (`FileCacheStore`)
  on mobile and desktop, memory (`MemCacheStore`, 32 MB LRU) on web
* New `TileCacheManager.isInMemory`, true on web, false everywhere else
* Fix: `setCacheMaxAge` did nothing. The duration was tracked but never passed
  to the tile provider, so tiles only expired when the server said so. It is
  now wired through as `maxStale`, which means the documented 30 day default
  actually applies
* Verified with a real `flutter build web --release`, wasm dry run passes too

Nothing to change on your side. If you were relying on tiles never expiring,
call `TileCacheManager.setCacheMaxAge()` with a longer duration.

## 0.0.3

Not a breaking change, but worth doing: CARTO started requiring an API key on
`basemaps.cartocdn.com` in late August 2026. Tiles still load without one, they
just come back with an "API KEY REQUIRED" watermark.

* Added optional `apiKey` on `MapTileLayer`, appended to the OSM tile URL as `key`
* Added `MapTileLayer.defaultApiKey` so you can set the key once in `main()`
* Empty or null key falls back to the old keyless URL, nothing breaks
* API key is hashed into the widget cache key instead of stored in plain text
* Bumped dependencies: flutter_map 8.3.2, flutter_map_cache 2.1.0,
  http_cache_file_store 2.0.2, path_provider 2.1.6, dio_cache_interceptor 4.0.7
* Example now uses latlong2 0.10.1 and flutter_lints 6.0.0

If you were already caching watermarked tiles, call `TileCacheManager.clearCache()`
once after adding your key.

## 0.0.2

* Fixed dependency compatibility: use CacheStore base type for broader version support
* Added pub.dev topics for better discoverability
* Improved compatibility with lower-bound dependency versions

## 0.0.1

* Initial release
* 3 map tile providers: OpenStreetMap (CartoDB), Google Maps, Satellite (ArcGIS)
* Built-in disk caching with configurable max age (default 30 days)
* Automatic dark mode support for OSM and Google Maps
* Locale-aware labels for Google Maps tiles
* Widget caching to prevent unnecessary rebuilds
* Fallback to non-cached tiles if cache initialization fails
