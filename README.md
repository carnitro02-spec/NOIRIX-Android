# NOIRIX Android — Flutter migration

This branch contains the independent Flutter Android app. The existing NOIRIX website and the original WebView app on `main` are preserved separately.

## Current app foundation

- Flutter stable 3.41.0 / Dart
- Android application ID: `com.noirix.wallpapers`
- Black and purple NOIRIX visual system
- Remote catalogue: `https://carnitro02-spec.github.io/Noirix/wallpapers.json`
- Remote wallpaper images from the existing GitHub Pages website
- Lazy grid rendering and cached network images
- Existing category order, including the Live placeholder
- Search, trending selection, local favorites, wallpaper details and gallery download
- Gallery saving through the `gal` plugin
- GitHub Actions cloud build; no local Android Studio installation required

## Existing catalogue

The current website catalogue contains 310 wallpaper records across Dark, Aura, Nature, Cars, Anime, Space, Abstract, Aesthetic and Animals. The Flutter app reads this catalogue remotely so website wallpaper additions can appear without bundling all images into the APK.

The website repository is not changed by this Flutter branch.

## Build and validation

The GitHub Actions workflow runs dependency resolution, Dart formatting, static analysis, unit tests, Android APK/App Bundle builds and an Android emulator launch smoke test.

The generated Android platform folder is created in CI to keep local setup lightweight. The current release build is for testing only: Play Store release signing, AdMob IDs, and real-device validation must be completed before publishing.

## Development branch

Use `flutter-migration` for Flutter app work. Do not replace `main` until the Flutter build and real-device checks are satisfactory.
