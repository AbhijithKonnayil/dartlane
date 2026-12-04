/// A Google Play release track.
class PlayTrack {
  const PlayTrack._(this.name);

  /// A closed or custom track, by the name shown in Play Console.
  const PlayTrack.custom(this.name);

  /// Looks a track up by name; unknown names become custom tracks.
  factory PlayTrack.parse(String name) => switch (name) {
    'internal' => internal,
    'alpha' => alpha,
    'beta' => beta,
    'production' => production,
    _ => PlayTrack.custom(name),
  };

  /// Internal testing.
  static const internal = PlayTrack._('internal');

  /// Closed testing (the default closed track).
  static const alpha = PlayTrack._('alpha');

  /// Open testing.
  static const beta = PlayTrack._('beta');

  /// Production.
  static const production = PlayTrack._('production');

  /// The track name sent to the API.
  final String name;

  @override
  String toString() => name;
}
