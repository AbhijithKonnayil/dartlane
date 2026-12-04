# Google Play lane: spike design note

Issue: #61. Question: can Dartlane upload an AAB to the Play internal track
through the Play Developer API in pure Dart, and what would it cost?

**Answer: yes.** The upload is four plain REST calls, the auth stack Dartlane
already uses for Firebase covers it, and nothing needs Ruby, Gradle plugins or
native code. Estimate: about **4 to 6 working days** for a first usable
`dartlane_google_play` package, plus a real-account smoke test that only the
maintainer can do (see [Effort](#effort-estimate)).

> Status of this note: written from the published API reference and the
> existing Firebase action. The calls below were **not** run against a live
> Play Console account in this spike; that is the first item of the follow-up.

## The API flow

The Play Developer API (`androidpublisher` v3) changes an app through an
**edit**: a transaction that is opened, modified and then committed.
Base URL: `https://androidpublisher.googleapis.com`. OAuth scope:
`https://www.googleapis.com/auth/androidpublisher`.

| # | Call | Purpose |
|---|---|---|
| 1 | `POST /androidpublisher/v3/applications/{package}/edits` | Open an edit, returns `id`. |
| 2 | `POST /upload/androidpublisher/v3/applications/{package}/edits/{id}/bundles?uploadType=media` | Upload the `.aab` (`Content-Type: application/octet-stream`). Returns `versionCode` and `sha256`. |
| 3 | `PUT /androidpublisher/v3/applications/{package}/edits/{id}/tracks/{track}` | Put the version code on a track with a status and release notes. |
| 4 | `POST /androidpublisher/v3/applications/{package}/edits/{id}:commit` | Make it live. Nothing before this is visible. |

Optional between 3 and 4:

- `POST .../edits/{id}:validate` to catch a bad release before committing.
- `POST /upload/.../edits/{id}/apks/{versionCode}/deobfuscationFiles/proguard?uploadType=media`
  for the R8/ProGuard mapping file, so crash reports are readable.
- `DELETE .../edits/{id}` to abandon the edit on failure, instead of letting it
  expire.

Track body for step 3:

```json
{
  "track": "internal",
  "releases": [{
    "name": "1.2.3 (45)",
    "versionCodes": ["45"],
    "status": "completed",
    "releaseNotes": [{ "language": "en-US", "text": "Fixes login" }]
  }]
}
```

`status` is `draft`, `inProgress` (needs `userFraction`, 0 < f < 1),
`halted` or `completed`. Standard track names: `internal`, `alpha` (closed),
`beta` (open) and `production`. Custom closed tracks use their own name.

## Fit with what exists

| Need | Existing piece | Gap |
|---|---|---|
| Authenticated `http.Client` | `connectToFirebase` in `dartlane_firebase` (`googleapis_auth`, service account or ADC) | Hard-coded `cloud-platform` scope and Firebase naming. Needs a scope parameter. |
| Upload, poll, error mapping | `FirebaseDistribute` | Play has no long-running operation to poll; the upload response is synchronous. |
| Testing without network | `FakeHttp` in `dartlane_core/testing` | None. Stubs match on `METHOD url`, which suits the four calls. |
| AAB path | `BuildResult.path` from `FlutterBuild.appBundle` | None. |
| `doctor` check | `FirebaseCredentialsCheck` | A Play variant is the same file check. |
| Version numbers | `ReadPubspecVersion` and `BumpPubspecVersion` (`dartlane_flutter`) | Play rejects a reused `versionCode`; see Pitfalls. |

### Proposed shape

New package `packages/dartlane_google_play`, mirroring `dartlane_firebase`:

```dart
final build = await ctx.run(FlutterBuild.appBundle(flavor: 'prod'));
await ctx.run(
  PlayUpload(
    build.path,
    packageName: 'com.example.app',
    track: PlayTrack.internal,          // internal | alpha | beta | production | custom
    status: PlayReleaseStatus.completed,
    releaseNotes: {'en-US': 'Fixes login'},
    mappingFile: 'build/app/outputs/mapping/release/mapping.txt',
  ),
);
```

- `PlayUpload extends LaneAction<PlayUploadResult>`; the result carries
  `versionCode`, `track`, `editId` and `sha256`.
- `playLanes()` adds a ready-made `play_upload` lane with `--package`,
  `--file`, `--track`, `--status`, `--user-fraction`, `--release-notes`,
  `--release-notes-file`, `--service-account`, like `firebaseLanes()`.
- `dryRunResult` validates arguments and the file, and sends nothing.
- `playChecks()` for `dartlane doctor`.

### Decisions to make

1. **Raw `http` or the `googleapis` package?** `googleapis` ships a generated
   `androidpublisher/v3` client with resumable uploads built in. It is a very
   large dependency for four endpoints, and `FirebaseDistribute` already shows
   raw `http` is small and easy to fake. **Recommendation: raw `http`, simple
   streamed upload first**, resumable upload as a follow-up if large bundles
   time out. Either way `FakeHttp` works, because both sit on `http.Client`.
2. **Where does the Google auth helper live?** Options: copy it into the new
   package with a scope parameter (fast, some duplication), move it into
   `dartlane_core` (adds `googleapis_auth` to core, which today only needs
   `http`), or a tiny shared package. **Recommendation: copy for 0.x, extract
   when a third Google consumer appears.**
3. **Should the action commit?** Yes by default. A `commit: false` option
   leaves the edit open for the caller; low value, skip until asked.

## Pitfalls found while reading the API

- **The first release of a new app cannot be created through the API.** The app
  must already exist in Play Console and have had one manual upload. Until the
  app leaves draft state, only `draft` release status is accepted. Docs must
  say so, and the action should translate the API error into this hint.
- **The service account needs Play Console access, not just IAM.** Create the
  key in Google Cloud, then invite its email under Play Console > Users and
  permissions with release permissions for the app. This is the single most
  common setup failure with Fastlane `supply` too; a clear `UserError` hint is
  worth the effort.
- **`versionCode` must be higher than anything already uploaded**, on any
  track. A CI build number or the date is the usual source. Dartlane has the
  `BumpPubspecVersion` action, and `PlayTrackVersions` reads the latest version
  code on a track, so a lane can use that plus one. It reads one track at a
  time; Play checks every track, so compare the tracks you use.
- **Play App Signing.** Upload keys are fine, but the Android build must be
  signed with the registered upload key. Dartlane does not manage keystores.
- **Edits expire** if left open, and concurrent edits on one app can conflict
  at commit. Retry commit once on HTTP 409, otherwise fail.
- **Quota** is generous (200k queries per day by default); retries are not a
  concern for a release lane.
- **Release notes** are per language, limited to 500 characters each. The
  action should fail early on overlong text.

## Testing strategy

All unit tests use `FakeHttp`, as the Firebase tests do:

- happy path: four requests, in order, with the expected URLs and body;
- Play error body (`{"error": {"message": ...}}`) becomes `ActionFailed` with
  the message;
- 403 "caller does not have permission" becomes the Console-permissions hint;
- missing file, bad package name, `userFraction` with a non-`inProgress` status
  and overlong notes become `UserError` before any request;
- dry run sends nothing;
- failed upload deletes the edit.

One manual smoke test with a real service account and a throwaway app on the
internal track is required before release. It cannot run in CI without
publishing credentials, so it is a release checklist item, not a test.

## Effort estimate

| Work | Days |
|---|---|
| Package skeleton, credentials with scope, `doctor` check | 0.5 |
| `PlayUpload` action: edit, bundle upload, track, commit, validate, cleanup | 1.5 |
| Error mapping, hints, notes limits, retries | 0.5 |
| `playLanes()` and args | 0.5 |
| Unit tests with `FakeHttp` | 1 |
| Docs: Console setup guide, quick-start section, README | 0.5 |
| Live smoke test and fixes (needs maintainer's Play account) | 0.5 to 1 |
| **Total** | **about 4.5 to 5.5** |

Add 1 to 2 days if resumable upload and the deobfuscation (mapping) file are
required for the first release rather than a follow-up. Risk is low: the API is
stable and well documented. The main uncertainty is account setup, not code.

## Recommendation

Proceed after 0.1.0 ships. Split into three issues: (1) credentials refactor
and package skeleton, (2) `PlayUpload` and `playLanes`, (3) docs and live smoke
test. Keep Play ahead of iOS, as the PRD roadmap already orders them.
