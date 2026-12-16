# Sprout shared and personal AI

The APK defaults to the shared allowance. There is no access code or sign-in. Profile → Settings → Gemini AI opens a guide to [Google AI Studio](https://aistudio.google.com/apikey). The app validates a personal key against Google's model list before storing it using Flutter Secure Storage. Personal requests go directly to Google with the key in the request header. Removing the key from the device restores shared mode. Revocation is separate in AI Studio.

## Shared requests

Deploy only the production files under this directory to the Vercel project `sprout-kitchen-ai`. Set `GEMINI_API_KEY` as a sensitive production variable. Keep secrets outside Flutter builds. Earlier access codes are ignored. The only supported actions are vision and English/Hindi translation.

The Android Keystore creates a hardware-attested key on first use. Requests include a timestamp, nonce, certificate chain and a signature covering the payload. The server verifies Google trust roots, revocation, boot state, app package and signing digest. If you change the APK signing certificate or package, update the verifier and tests before rollout. The verifier accepts the production release certificate. Follow the [production signing guide](../docs/RELEASE.md) before public distribution.

The production firewall on `/api/kitchen` limits shared traffic to six requests per IP per 10-minute regional window. Devices on the same network may share a limit. Replay protection and burst counters inside the function apply per warm instance. A strict global daily budget would require shared state. Google quotas can apply earlier. Devices without supported attestation can use a personal key.

Run `node --test backend/verify.test.js` with OpenSSL installed to test the signature checks using an isolated test root. Set the OPENSSL environment variable to its executable path if necessary. Tests never use production credentials.

## Offline catalog

The Flutter build bundles `assets/catalog.json`. After updating the local recipe archive and ImageKit inventory, run `python tool/build_recipe_catalog.py` from the repository root and verify `flutter test test/offline_catalog_test.dart`. The generator expects the existing local archive and ID mapping. Update its dataset size check when intentionally changing the catalog. Ship a new app build to distribute changes. Images load from ImageKit and may be cached on the phone.

Supabase sync is disabled by default. The existing optional cloud integration can be enabled with `--dart-define=SPROUT_CLOUD_SYNC=true` once the project is available. This does not replace the bundled catalog.
