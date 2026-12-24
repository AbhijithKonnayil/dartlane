## 0.1.0-dev.3

 - **FIX**: declare supported platforms in pubspec. ([53a65aae](https://github.com/AbhijithKonnayil/dartlane/commit/53a65aaed18614b59dde0e025bd69c2c9d0e9594))
 - **DOCS**: update package descriptions for clarity and detail. ([1dd73104](https://github.com/AbhijithKonnayil/dartlane/commit/1dd73104de2a196ffce1fc2b52a93b914b07d3d4))
 - **DOCS**: add example code. ([ddcbe5d8](https://github.com/AbhijithKonnayil/dartlane/commit/ddcbe5d8a896a72c9fabd24d21e4e57475986a83))
 - **DOCS**: update README files for improved clarity and installation instructions. ([3369a883](https://github.com/AbhijithKonnayil/dartlane/commit/3369a8836e3a51314b571664c91dfd0661cd35ac))

## 0.1.0-dev.2

> Note: This release has breaking changes.

 - **FIX**: update Dart SDK version to 3.10 across all packages. ([4e927d3c](https://github.com/AbhijithKonnayil/dartlane/commit/4e927d3c183cc8b0ff7983991ef76882a64eb90d))
 - **FEAT**: add upload progress tracking for file uploads in Firebase and Google Play actions. ([c8f341ab](https://github.com/AbhijithKonnayil/dartlane/commit/c8f341ab78d9e7b5d515ddb02f740729f354ff43))
 - **FEAT**(dartlane_core): add progress tracking for long-running steps in LaneLogger. ([8db73e8f](https://github.com/AbhijithKonnayil/dartlane/commit/8db73e8fd9c99134a0e63ba589ea9c588518fa9d))
 - **FEAT**: remove 'publish_to' field from pubspec.yaml files. ([9fe6ae6b](https://github.com/AbhijithKonnayil/dartlane/commit/9fe6ae6b776d30ab08a8b60a4444deac9aa03574))
 - **FEAT**: implement secrets management with masking in logs. ([5566389b](https://github.com/AbhijithKonnayil/dartlane/commit/5566389bb8d5ff9b278039d90902b926c5075dd4))
 - **FEAT**: add --dry-run option for lane execution. ([b8db2d81](https://github.com/AbhijithKonnayil/dartlane/commit/b8db2d8126a909a758301651e8ee4e4f79bb365b))
 - **FEAT**: add doctor command to check Dart SDK and project setup. ([55e1f304](https://github.com/AbhijithKonnayil/dartlane/commit/55e1f304317881260eee2d6774850b020c9c66cb))
 - **FEAT**: add list command to display available lanes and integrate with run command. ([7d256f7d](https://github.com/AbhijithKonnayil/dartlane/commit/7d256f7dcef1d926bcba97cab8bf9975f3e0158c))
 - **FEAT**: implement LaneArgs for command line argument parsing and update related tests. ([4e2fcacd](https://github.com/AbhijithKonnayil/dartlane/commit/4e2fcacd4d1858bbe6a2e0bf02b0d290a00b7f38))
 - **FEAT**: enhance shell command execution with output streaming and error handling. ([68a60f09](https://github.com/AbhijithKonnayil/dartlane/commit/68a60f099f9cea23c62643fc56de20f8c799e562))
 - **FEAT**: refactor action classes to extend LaneAction for better consistency. ([dbd1e267](https://github.com/AbhijithKonnayil/dartlane/commit/dbd1e2677a249023b44d374cde54929c5bf8c855))
 - **FEAT**: refactor action handling by introducing LaneAction class and updating LaneContext to use it. ([d2f74dab](https://github.com/AbhijithKonnayil/dartlane/commit/d2f74dab97320a06c37599e46ea6dfe6df3ec180))
 - **FEAT**: add CI documentation and enhance LaneLogger comments for platform support. ([10669e4c](https://github.com/AbhijithKonnayil/dartlane/commit/10669e4c4652e5e9df7dbd6c126ac2de37ea6edf))
 - **FEAT**: enhance logging in runLanes with verbose output and GitHub Actions annotations. ([755a64ac](https://github.com/AbhijithKonnayil/dartlane/commit/755a64ac63d94824a6ecc9afd446b22b335eafa2))
 - **FEAT**: enhance LaneLogger with GitHub Actions support and interactive confirmation. ([de7af6a5](https://github.com/AbhijithKonnayil/dartlane/commit/de7af6a5edab9a25cf5e6eb977dab7cb75e2a929))
 - **FEAT**: add error handling actions for user misconfiguration and action failures. ([2f73833b](https://github.com/AbhijithKonnayil/dartlane/commit/2f73833ba64adcffb00832ab329ca9594c9d3a87))
 - **FEAT**: introduce LaneError handling with UserError and ActionFailed classes. ([c53be8d2](https://github.com/AbhijithKonnayil/dartlane/commit/c53be8d2740d1272abc2cfa5bdcc8324f3af5ea4))
 - **FEAT**: add HTTP dependency and implement tests for LaneContext and ProcessShell. ([a6180936](https://github.com/AbhijithKonnayil/dartlane/commit/a6180936df5cc6542506e7c6b085202fccba0625))
 - **FEAT**: add LaneShell interface and ProcessShell implementation for command execution. ([41b2cdcd](https://github.com/AbhijithKonnayil/dartlane/commit/41b2cdcda47be6ac7aaf06b48efca9e70faf9e1a))
 - **FEAT**: add fake HTTP client and lane context for testing purposes. ([4cfe4545](https://github.com/AbhijithKonnayil/dartlane/commit/4cfe45458da50f9ff9a98c98da83bdcfbd50cc6f))
 - **FEAT**: add unit tests for LaneContext and LaneLogger functionality. ([700c12fe](https://github.com/AbhijithKonnayil/dartlane/commit/700c12fe63452b3781d3786f7771ee3819f97085))
 - **FEAT**: implement core classes for lane execution and context management. ([a2eb06ce](https://github.com/AbhijithKonnayil/dartlane/commit/a2eb06ce1687f8368bd3285c65fe63b7f915ebfb))
 - **FEAT**: add LaneLogger class for terminal output handling. ([d108b791](https://github.com/AbhijithKonnayil/dartlane/commit/d108b79177fa02c4d83186fbd62b6ed549f699ee))
 - **FEAT**: add ExitCodes class for process exit codes used by the runner. ([3ae2973b](https://github.com/AbhijithKonnayil/dartlane/commit/3ae2973b0433871812c481615016d28c67548f82))
 - **BREAKING** **REFACTOR**(dartlane_core): rename LaneProgress to LaneLoggerProgress. ([43d362d7](https://github.com/AbhijithKonnayil/dartlane/commit/43d362d7e61d4db3bee279672d5ea9f08e7d6897))
 - **BREAKING** **FEAT**(dartlane_flutter): add target option and rename BuildTarget to ExecutableType. ([04c8964f](https://github.com/AbhijithKonnayil/dartlane/commit/04c8964ff0e0f3c10d2bac680ebe5a2487aefda3))

## 0.1.0-dev.1

- First release.
