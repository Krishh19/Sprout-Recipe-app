# Publish an Android APK on GitHub

Use a GitHub Release for the APK. Keep the binary, signing key and local credentials out of the Git commit. The commands below use PowerShell from the repository root.

## 1. Choose the version and signing identity

Check [existing releases](https://github.com/Krishh19/Sprout-Recipe-app/releases) and the highest Android version code you have distributed, including split APKs. This example uses `v1.2.0` and `4001`. Use an unused tag and a higher build number than all previous APKs. If you update `version:` in `pubspec.yaml`, include that change in the release commit.

Android updates must use a compatible signing certificate. **Keep the original release key if you already have one.** Changing to a new signing key can require users to uninstall the old app, which can erase local data.

This repository reads `android/key.properties` and requires a dedicated release signing configuration. The word `release` in a filename does not guarantee a production certificate.

### First production signing key

Skip this section if you already have a release keystore. Otherwise, choose a new filename outside the repository and keep a secure backup. With the JDK on your PATH, run the following command and answer the password prompts.

```powershell
keytool -genkeypair -v -keystore "$HOME/sprout-release.jks" -storetype JKS -alias sprout -keyalg RSA -keysize 2048 -validity 10000
```

Create the ignored file `android/key.properties` locally. Replace each placeholder. Use an absolute path with forward slashes on Windows.

```properties
storeFile=C:/Users/YOUR_USERNAME/sprout-release.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=sprout
keyPassword=YOUR_KEY_PASSWORD
```

Check the public certificate fingerprint.

```powershell
keytool -list -v -keystore "$HOME/sprout-release.jks" -alias sprout
```

**Shared Gemini depends on the certificate.** Before switching signers, update the expected SHA-256 fingerprint in [the verifier](../backend/verify.js) and [its test fixture](../backend/verify.test.js). Use lowercase hexadecimal without colons. Check that the package name matches the APK. Redeploy the [Vercel backend](../backend/README.md) and test a shared scan and translation on a compatible phone. Replacing the only trusted fingerprint will also stop shared AI on older builds. Personal Gemini keys work independently of this check.

## 2. Review and push the source

Make the screenshot changes before committing. Review new files as well as tracked modifications.

```powershell
git status --short
git diff --check
flutter pub get
flutter test
git add -A
git diff --cached --stat
git diff --cached --check
```

Review the staged list for keys, personal files, APKs and unwanted deletions. Keep `assets/catalog.json` and the lockfiles. After confirming the staged changes, commit and push.

```powershell
git commit -m "Prepare Sprout for offline cooking and optional Gemini keys"
git push origin main
git rev-parse HEAD
```

## 3. Build and verify

The example produces a single universal APK. Omit `--split-per-abi` when you want one download that covers the supported Android architectures.

```powershell
$version = '1.2.0'
$buildNumber = 4001
if (!(Test-Path -LiteralPath 'android/key.properties')) { throw 'Configure release signing first.' }
flutter build apk --release --build-name=$version --build-number=$buildNumber
if ($LASTEXITCODE -ne 0) { throw 'APK build failed.' }
$apk = "build/app/outputs/flutter-apk/Sprout-v$version.apk"
Copy-Item -LiteralPath 'build/app/outputs/flutter-apk/app-release.apk' -Destination $apk
Get-FileHash -LiteralPath $apk -Algorithm SHA256
```

Use the Android SDK's `apksigner` to verify the APK. Adjust the SDK path for a custom installation.

```powershell
$signer = Get-ChildItem "$env:LOCALAPPDATA/Android/Sdk/build-tools/*/apksigner.bat" | Sort-Object FullName -Descending | Select-Object -First 1
& $signer.FullName verify --print-certs $apk
```

Compare the **certificate SHA-256** to the release key fingerprint. The **file SHA-256** from `Get-FileHash` is the checksum to share with users. Install the exact file on a phone and test offline browsing, pantry matches, scanning, translations and a cooking timer. Check that your catalog and image licenses permit redistribution.

## 4. Attach the file

1. Open [Draft a new release](https://github.com/Krishh19/Sprout-Recipe-app/releases/new).
2. Under **Choose a tag**, create the matching tag, for example `v1.2.0`. Target the commit you pushed. If using `main`, confirm its latest commit still matches `git rev-parse HEAD`.
3. Enter a title and release notes. Include the APK file checksum, any signing change, and device requirements for shared AI.
4. Drag `build/app/outputs/flutter-apk/Sprout-v1.2.0.apk` into the release assets area. Wait for the upload to finish. Save a draft first if you need to review the files.
5. Publish the release. For a stable build, mark it as the latest release. Open the public release page and confirm that **Assets** contains the APK alongside GitHub's source archives.

## References

- [GitHub release management](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository)
- [Android app signing](https://developer.android.com/studio/publish/app-signing)
- [Flutter Android deployment](https://docs.flutter.dev/deployment/android)
