/// Which part of a `PubspecVersion` to increase.
enum VersionBump {
  /// `1.2.3` becomes `2.0.0`.
  major,

  /// `1.2.3` becomes `1.3.0`.
  minor,

  /// `1.2.3` becomes `1.2.4`.
  patch,

  /// `1.2.3+45` becomes `1.2.3+46`.
  build,
}
