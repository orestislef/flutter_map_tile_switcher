import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_map_tile_switcher/flutter_map_tile_switcher.dart';

const _keylessOsmUrl =
    'https://{s}.basemaps.cartocdn.com/{style}/{z}/{x}/{y}{scale}.png';

void main() {
  group('MapTileType', () {
    test('fromId returns correct type', () {
      expect(MapTileType.fromId(0), MapTileType.osm);
      expect(MapTileType.fromId(1), MapTileType.google);
      expect(MapTileType.fromId(-1), MapTileType.satellite);
    });

    test('fromId returns google for unknown id', () {
      expect(MapTileType.fromId(99), MapTileType.google);
    });

    test('fromName returns correct type', () {
      expect(MapTileType.fromName('osm'), MapTileType.osm);
      expect(MapTileType.fromName('google'), MapTileType.google);
      expect(MapTileType.fromName('satellite'), MapTileType.satellite);
    });

    test('fromName returns google for unknown name', () {
      expect(MapTileType.fromName('unknown'), MapTileType.google);
    });

    test('id values are correct', () {
      expect(MapTileType.osm.id, 0);
      expect(MapTileType.google.id, 1);
      expect(MapTileType.satellite.id, -1);
    });

    test('the ids and names apps have stored do not move', () {
      // Apps persist these. A new type gets a new id, these three stay.
      expect(
        {for (final type in MapTileType.values) type.name: type.id},
        {'osm': 0, 'google': 1, 'satellite': -1},
      );
    });
  });

  group('CartoLightStyle', () {
    test('each style points at its CARTO path', () {
      expect(CartoLightStyle.voyager.path, 'rastertiles/voyager');
      expect(CartoLightStyle.positron.path, 'light_all');
    });
  });

  group('TileCacheManager', () {
    test('default cache max age is 30 days', () {
      expect(TileCacheManager.defaultCacheMaxAge, const Duration(days: 30));
    });

    test('setCacheMaxAge updates cache duration', () {
      final original = TileCacheManager.cacheMaxAge;
      TileCacheManager.setCacheMaxAge(const Duration(days: 7));
      expect(TileCacheManager.cacheMaxAge, const Duration(days: 7));
      // Reset
      TileCacheManager.setCacheMaxAge(original);
    });

    test('uses the disk store off the web', () {
      // These tests run on the VM, so the io branch of the conditional
      // import is the one that got compiled in.
      expect(TileCacheManager.isInMemory, isFalse);
    });
  });

  group('MapTileLayer.resolveApiKey', () {
    tearDown(() => MapTileLayer.defaultApiKey = null);

    test('returns null when nothing is set', () {
      expect(MapTileLayer.resolveApiKey(null), isNull);
    });

    test('returns the key that was passed in', () {
      expect(MapTileLayer.resolveApiKey('abc123'), 'abc123');
    });

    test('treats an empty key as no key', () {
      expect(MapTileLayer.resolveApiKey(''), isNull);
    });

    test('falls back to defaultApiKey', () {
      MapTileLayer.defaultApiKey = 'global123';
      expect(MapTileLayer.resolveApiKey(null), 'global123');
    });

    test('per layer key wins over defaultApiKey', () {
      MapTileLayer.defaultApiKey = 'global123';
      expect(MapTileLayer.resolveApiKey('local456'), 'local456');
    });

    test('empty defaultApiKey is ignored', () {
      MapTileLayer.defaultApiKey = '';
      expect(MapTileLayer.resolveApiKey(null), isNull);
    });
  });

  group('MapTileLayer.resolveUrlTemplate', () {
    const template = 'https://tiles.example.com/{z}/{x}/{y}.png';

    test('returns null when nothing is set', () {
      expect(MapTileLayer.resolveUrlTemplate(null), isNull);
    });

    test('returns the template that was passed in', () {
      expect(MapTileLayer.resolveUrlTemplate(template), template);
    });

    test('treats an empty template as no template', () {
      expect(MapTileLayer.resolveUrlTemplate(''), isNull);
    });
  });

  group('MapTileLayer.googleTileScale', () {
    test('stays at 1 below a pixel ratio of 1.5', () {
      expect(MapTileLayer.googleTileScale(1), 1);
      expect(MapTileLayer.googleTileScale(1.25), 1);
      expect(MapTileLayer.googleTileScale(1.49), 1);
    });

    test('goes to 2 from a pixel ratio of 1.5', () {
      expect(MapTileLayer.highDensityPixelRatio, 1.5);
      expect(MapTileLayer.googleTileScale(1.5), 2);
      expect(MapTileLayer.googleTileScale(2.625), 2);
      expect(MapTileLayer.googleTileScale(4), 2);
    });
  });

  group('MapTileLayer.googleTileUrl', () {
    test('scale 1 is the plain road map url', () {
      expect(
        MapTileLayer.googleTileUrl(scale: 1),
        'https://mt{s}.google.com/vt/lyrs=m&hl={hl}&gl={gl}&x={x}&y={y}&z={z}',
      );
    });

    test('scale 2 adds the scale to the same url', () {
      expect(
        MapTileLayer.googleTileUrl(scale: 2),
        '${MapTileLayer.googleTileUrl(scale: 1)}&scale=2',
      );
    });

    test('the url carries no pinned map version', () {
      expect(MapTileLayer.googleTileUrl(scale: 1), isNot(contains('@')));
      expect(MapTileLayer.googleTileUrl(scale: 2), isNot(contains('@')));
    });
  });

  group('MapTileLayer.osmTileUrl', () {
    test('without a key the url has no key placeholder', () {
      final (url, options) = MapTileLayer.osmTileUrl(
        darkMode: false,
        apiKey: null,
      );
      expect(url, _keylessOsmUrl);
      expect(options.containsKey('apiKey'), isFalse);
      expect(options['scale'], '@2x');
    });

    test('light mode defaults to voyager', () {
      final (_, options) = MapTileLayer.osmTileUrl(
        darkMode: false,
        apiKey: null,
      );
      expect(options['style'], 'rastertiles/voyager');
    });

    test('positron brings back light_all', () {
      final (_, options) = MapTileLayer.osmTileUrl(
        darkMode: false,
        apiKey: null,
        lightStyle: CartoLightStyle.positron,
      );
      expect(options['style'], 'light_all');
    });

    test('the light style does not touch the dark tiles', () {
      for (final style in CartoLightStyle.values) {
        final (_, options) = MapTileLayer.osmTileUrl(
          darkMode: true,
          apiKey: null,
          lightStyle: style,
        );
        expect(options['style'], 'dark_all');
      }
    });

    test('with a key the url gets the key placeholder', () {
      final (url, options) = MapTileLayer.osmTileUrl(
        darkMode: false,
        apiKey: 'abc123',
      );
      expect(url, '$_keylessOsmUrl?key={apiKey}');
      expect(options['apiKey'], 'abc123');
    });

    test('dark mode still picks the dark style', () {
      final (_, options) = MapTileLayer.osmTileUrl(
        darkMode: true,
        apiKey: 'abc123',
      );
      expect(options['style'], 'dark_all');
    });

    test('every placeholder in the url has a value', () {
      final (url, options) = MapTileLayer.osmTileUrl(
        darkMode: false,
        apiKey: 'abc123',
      );
      // {s}, {z}, {x}, {y} are filled in by flutter_map itself.
      const providedByFlutterMap = {'s', 'z', 'x', 'y'};
      final placeholders = RegExp(r'\{(\w+)\}')
          .allMatches(url)
          .map((m) => m.group(1)!)
          .where((p) => !providedByFlutterMap.contains(p));
      for (final p in placeholders) {
        expect(
          options.containsKey(p),
          isTrue,
          reason: 'missing value for {$p}',
        );
      }
    });
  });

  group('MapTileLayer.cacheKeyFor', () {
    String keyFor({
      int keepBuffer = 5,
      String packageName = 'app',
      String? apiKey,
      int tileScale = 1,
      CartoLightStyle lightStyle = CartoLightStyle.voyager,
      String? urlTemplate,
      List<String> subdomains = const ['a', 'b', 'c'],
      int maxNativeZoom = 19,
    }) => MapTileLayer.cacheKeyFor(
      mapType: MapTileType.google,
      darkMode: false,
      lang: 'el',
      country: 'GR',
      packageName: packageName,
      keepBuffer: keepBuffer,
      apiKey: apiKey,
      tileScale: tileScale,
      lightStyle: lightStyle,
      urlTemplate: urlTemplate,
      subdomains: subdomains,
      maxNativeZoom: maxNativeZoom,
    );

    test('the same settings share a cached widget', () {
      expect(keyFor(), keyFor());
    });

    test('a different keepBuffer gets its own widget', () {
      expect(keyFor(keepBuffer: 2), isNot(keyFor(keepBuffer: 5)));
    });

    test('a different user agent gets its own widget', () {
      expect(keyFor(packageName: 'a'), isNot(keyFor(packageName: 'b')));
    });

    test('the api key itself never appears in the cache key', () {
      expect(keyFor(apiKey: 'secret-key-123'), isNot(contains('secret')));
      expect(keyFor(apiKey: 'one'), isNot(keyFor(apiKey: 'two')));
    });

    test('a different tile scale gets its own widget', () {
      expect(keyFor(tileScale: 1), isNot(keyFor(tileScale: 2)));
    });

    test('a different light style gets its own widget', () {
      expect(
        keyFor(lightStyle: CartoLightStyle.voyager),
        isNot(keyFor(lightStyle: CartoLightStyle.positron)),
      );
    });

    test('a different url template gets its own widget', () {
      const a = 'https://a.example.com/{z}/{x}/{y}.png';
      const b = 'https://b.example.com/{z}/{x}/{y}.png';
      expect(keyFor(urlTemplate: a), isNot(keyFor()));
      expect(keyFor(urlTemplate: a), isNot(keyFor(urlTemplate: b)));
      expect(keyFor(urlTemplate: a), isNot(contains('example.com')));
    });

    test('different subdomains or max zoom get their own widget', () {
      expect(keyFor(subdomains: const ['a']), isNot(keyFor()));
      expect(keyFor(maxNativeZoom: 17), isNot(keyFor()));
    });
  });
}
