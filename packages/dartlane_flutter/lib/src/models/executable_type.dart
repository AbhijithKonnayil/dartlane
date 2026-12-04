/// What kind of file `flutter build` produces.
enum ExecutableType {
  /// An Android APK: `flutter build apk`.
  apk(extension: 'apk'),

  /// An Android app bundle: `flutter build appbundle`.
  appbundle(extension: 'aab');

  const ExecutableType({required this.extension});

  /// The extension of the built file.
  final String extension;
}
