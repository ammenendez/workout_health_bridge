# Release preparation / Preparação de publicação

Version 0.1.0 is **unreleased**. The local repository has no commits or remote. Nothing
has been uploaded to GitHub or pub.dev. The root deliberately has `publish_to: none` while
it depends on a local audited health fork. Removing that line alone is not sufficient.

Before publishing:

1. Validate the Android real-device scenarios and compile/run iOS with full Xcode.
2. Review the dependency on Health Connect 1.2.0-alpha02; do not call it a stable SDK.
3. Choose a distributable dependency strategy: upstream the fixes, publish a correctly
   renamed fork, or fold the audited implementation into this plugin with license preserved.
   Update all package/native references if renaming. The current local path is for pilots.
4. Define repository owner, canonical public URLs and a private community-reporting contact.
   Update the podspec homepage to the actual project; its pub.dev URL is prospective only.
5. Review the full inventory, dependency patch/license and privacy checks. Do not include
   build outputs, local.properties, generated device paths, keystores or health exports.
6. Run CI including iOS. Then, when distribution is resolved, remove `publish_to: none`
   and run `flutter pub publish --dry-run`. Address every finding before requesting release.
7. Choose a semantic version, complete CHANGELOG and obtain explicit authorization before
   commit, push, repository publication, tags or pub.dev publication.

O código foi preparado para revisão open source, mas a distribuição ainda não está pronta
para um `pub publish` direto. A decisão sobre o fork e a validação em aparelhos permanecem
pendentes. Não há automação de publicação.

Use semantic versioning: patch for compatible fixes, minor for additive APIs, major for
breaking public contracts after 1.0. During 0.x, document breaking changes prominently and
increment the minor version. Treat the JSON schema version separately from package version.

## Reproducing the dependency patch

`third_party/UPSTREAM.json` records the upstream archive URL and SHA-256, plus the hashes
of all bundled files. `third_party/health.patch` contains the complete local delta, including
logging removal, behavior corrections and new mappings. Preserve the original MIT license.

To audit, download the recorded archive into a temporary directory, verify its SHA-256,
place its lib/android/ios and documented top-level files under `third_party/health` in that
temporary checkout, then apply `git apply third_party/health.patch` from its root. Compare
against this tree with `python3 tool/check_vendor.py`. Do not apply the patch twice.
