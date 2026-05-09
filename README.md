# Prabhatha Vachanam

A single-page Flutter Bible verse app with a daily verse, random verse generator, loved verses, and shareable verse images.

## Features

- Fetches the daily verse from `https://daily-bibleverse-api.onrender.com/daily`
- Fetches a random verse from `https://daily-bibleverse-api.onrender.com/`
- Shows every verse over a randomly selected local background image
- Uses a dark overlay so verse text stays readable
- Love button stores verses locally on the phone
- Top app bar love button opens saved verses as a reference list
- Tapping a saved verse opens it again as an image card
- Share button exports the verse card image to social apps
- Download button saves the verse card image to app storage
- Settings page supports light and dark mode



```bash
flutter pub get
```

Then restart the app.

## Setup

Install dependencies:

```bash
flutter pub get
```

Run the app:

```bash
flutter run
```

Run checks:

```bash
flutter analyze
flutter test
```

Build Android debug APK:

```bash
flutter build apk --debug
```