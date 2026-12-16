<p align="center">
  <img src="assets/mascot/sprout_cooking.webp" width="112" alt="Sprout cooking" />
</p>

<h1 align="center">Sprout</h1>
<p align="center"><strong>Find dinner in the ingredients you already have.</strong></p>
<p align="center">
  <a href="https://github.com/Krishh19/Sprout-Recipe-app/releases/latest">Download the Android APK</a> ·
  <a href="#run-locally">Run locally</a> ·
  <a href="docs/RELEASE.md">Publish a release</a>
</p>

Sprout is a Flutter cooking app with **4,225 recipes bundled on the device**. Add tomatoes, paneer and spinach to your pantry, then see which dishes you can make and which ingredients you still need. Search, pantry matching and cooking instructions work offline.

## A tour of the kitchen

| Home | Scan ingredients | Recipe details |
| :---: | :---: | :---: |
| <img src="screenshots/01_home_screen.png" width="225" alt="Home with pantry shortcuts and quick meals" /> | <img src="screenshots/02_ingredient_scanner.png" width="225" alt="Ingredient scanner" /> | <img src="screenshots/03_recipe_details.png" width="225" alt="Recipe details and ingredient checklist" /> |

| Cooking mode | My kitchen |
| :---: | :---: |
| <img src="screenshots/04_cooking_mode.png" width="225" alt="Step-by-step cooking mode" /> | <img src="screenshots/05_profile_dietary.png" width="225" alt="Profile and kitchen preferences" /> |

[Browse the screenshot gallery](screenshots/)

## What you can do

- **Find a meal.** Enter ingredients, review a grocery photo with Gemini or scan a packaged food barcode. Filter by cuisine, time and diet.
- **Cook step by step.** Scale portions, check off ingredients, follow English or Hindi instructions and run multiple timers. Voice controls depend on device support.
- **Plan the week.** Save recipes to collections, schedule meals and send missing ingredients to the shopping list.
- **Track your cooking.** Review your cooking history, adjust a daily calorie goal and see estimated nutrition for logged portions.
- **Use Android shortcuts.** Add Quick Cook and Shopping List widgets, enable reminders and follow active timers from notifications.

## Install on Android

1. Open [Releases](https://github.com/Krishh19/Sprout-Recipe-app/releases) and expand **Assets** for the version you want.
2. Download the file ending in `.apk`. The ZIP and tar.gz links contain source code.
3. Open the APK on your phone and follow Android's installation prompts. If a checksum is provided, verify it before installing.

The screenshots and feature descriptions on this branch may be newer than the published APK.

## Gemini and privacy

Manual pantry entry, browsing and cooking require no API key. New AI scans and translations need an internet connection. Sprout caches successful translations on the device.

| Mode | How it works |
| --- | --- |
| Shared | Supported Android builds send the selected photo or recipe text and signed device proof through Sprout's Vercel function. Up to six requests per network address per 10 minutes, subject to availability. |
| Personal | Open **Profile → Settings → Gemini AI → Add a Gemini key**. Create a key in [Google AI Studio](https://aistudio.google.com/apikey), paste it into Sprout and tap **Verify and save**. Requests go directly to Google using your project's quota and billing settings. |

Sprout stores personal keys in device secure storage. Remove your key in Profile → Settings → Gemini AI to return to shared mode. To revoke a key, use Google AI Studio. Avoid including sensitive information in photos or recipe text. See [Google's Gemini API terms](https://ai.google.dev/gemini-api/terms) for data handling and eligibility.

Recipe photos load from ImageKit and may be cached locally. Barcode lookups use [Open Food Facts](https://world.openfoodfacts.org/). Review detected ingredients and translations before relying on them.

## Run locally

Use Flutter with **Dart 3.13 or newer within the 3.x series**, an Android SDK and a connected device or emulator. Run `flutter doctor` to check your setup.

```sh
git clone https://github.com/Krishh19/Sprout-Recipe-app.git
cd Sprout-Recipe-app
flutter pub get
flutter run
```

The default build loads [the bundled catalog](assets/catalog.json) and stores user data locally. Supabase sync is optional and disabled by default. No database import, server secret or environment file is needed for the default app.

A locally signed build has its own certificate. Use personal Gemini mode for development, or deploy [your own backend](backend/README.md) and configure its signing certificate and the app endpoint. A physical Android device is needed to check hardware-backed verification.

## Development

```sh
dart analyze
flutter test
```

To run the backend tests, install Node.js and OpenSSL, then run the following from the repository root.

```sh
cd backend
npm ci
cd ..
node --test backend/verify.test.js
```

| Directory | Contents |
| --- | --- |
| [lib/features](lib/features/) | Screens and cooking workflows |
| [lib/design](lib/design/) | Themes, components and motion |
| [lib/repositories](lib/repositories/) | Recipe search, ingredient matching and local persistence |
| [backend](backend/) | Vercel function and Android signature verification |
| [tool](tool/) | Maintainer tools for preparing and rebuilding the catalog |
| [supabase](supabase/) | Optional sync, older migrations and SQL tests |

## Contributing and licensing

See [Contributing](CONTRIBUTING.md), the [Code of Conduct](CODE_OF_CONDUCT.md) and the [security policy](SECURITY.md).

Sprout's source code is available under the [MIT License](LICENSE). Fonts include their own license files in [assets/fonts](assets/fonts/). Check the separate rights and attribution requirements for recipe data, photos and third-party services before redistributing them.
