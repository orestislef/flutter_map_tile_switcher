/// Enum representing the available map tile providers.
///
/// Each type maps to a different tile server:
/// - [osm]: OpenStreetMap via CartoDB (supports light/dark themes), or your
///   own tile server
/// - [google]: Google Maps road map
/// - [satellite]: Satellite imagery via ArcGIS
///
/// The ids are what apps store, they stay the same across versions.
enum MapTileType {
  /// OpenStreetMap tiles served via CartoDB.
  /// Supports automatic light/dark theme switching. The light style is
  /// picked with [CartoLightStyle].
  osm(0),

  /// Google Maps road map tiles.
  /// Supports dark mode via color matrix inversion.
  google(1),

  /// Satellite imagery tiles via ArcGIS World Imagery.
  /// No theme variations (satellite is satellite).
  satellite(-1);

  /// Numeric identifier for persistence/serialization.
  final int id;

  const MapTileType(this.id);

  /// Create a [MapTileType] from its numeric [id].
  /// Returns [google] if no match is found.
  static MapTileType fromId(int id) {
    return MapTileType.values.firstWhere(
      (e) => e.id == id,
      orElse: () => google,
    );
  }

  /// Create a [MapTileType] from its [name] string.
  /// Returns [google] if no match is found.
  static MapTileType fromName(String name) {
    return MapTileType.values.firstWhere(
      (e) => e.name == name,
      orElse: () => google,
    );
  }
}

/// The CARTO styles [MapTileType.osm] can show in light mode.
///
/// Dark mode is not affected, it always uses CARTO `dark_all`.
enum CartoLightStyle {
  /// CARTO Voyager, `rastertiles/voyager`. Coloured main roads and darker
  /// street names. The default.
  voyager('rastertiles/voyager'),

  /// CARTO Positron, `light_all`. A pale gray map that stays in the
  /// background, good under markers and other data drawn on top. The light
  /// style of every version before 0.2.0.
  positron('light_all');

  /// The style segment of the tile url on `basemaps.cartocdn.com`.
  final String path;

  const CartoLightStyle(this.path);
}
