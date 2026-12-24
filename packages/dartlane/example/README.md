# Example

Install the command line, then set up Dartlane from your Flutter app's root:

```sh
dart pub global activate dartlane
dartlane init                  # create a dartlane/ package with a first lane
dartlane doctor                # check your setup
dartlane list                  # show the lanes
dartlane run build --dry-run   # preview the lane
dartlane run build             # build a release APK
```

Add your own lanes to the `lanes` map in `dartlane/lanes.dart`. This one checks
the code, builds an APK and sends it to testers:

```dart
'beta': Lane('Build and ship to QA', (ctx) async {
  await ctx.run(const FlutterAnalyze());
  final build = await ctx.run(FlutterBuild.apk());
  await ctx.run(
    FirebaseDistribute(build.path, app: '<firebase app id>', groups: ['qa']),
  );
}),
```

```sh
dartlane run beta
```

See the [quick start](https://dartlane.aioncw.com/docs/quick-start/) for the
full walkthrough.
