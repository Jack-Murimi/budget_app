---
name: github-readme-writer
description: >-
  Write or upgrade GitHub README.md files with real app screenshots, shields.io
  badges, structured feature showcases, download/install tables, and verification
  checks. Use when the user asks to write, improve, or modernize a README with
  app pictures or screenshots.
---

# GitHub README Writer

Use this workflow to turn a sparse repository `README.md` into a high-trust, visual GitHub landing page backed by verified screenshots and accurate project facts.

## Recommended README Structure

1. **Centered Hero Header**
   - Use `<div align="center">` with the project logo (or `<picture>` with `prefers-color-scheme: dark` and `light` sources if dark/light SVGs exist).
   - Add an `<h1>` title, a 1-sentence value proposition, and concise `shields.io` badges (latest GitHub Release, CI workflow status, License, tech stack, and key trust badges like zero sensitive permissions).
   - Add quick anchor links (`Screenshots`, `Features`, `Download`, `Setup`, `Privacy & Legal`).

2. **Screenshot Gallery (`docs/screenshots/`)**
   - Render 4–6 screenshots side-by-side inside a responsive HTML `<table>` using `width="220"`–`"240"` (3 columns × 2 rows works cleanly on desktop and mobile GitHub views).
   - Pair each image with a short bold caption (`**Home (Light)**`, `**Onboarding**`, etc.).
   - Cover key flows: first-launch/onboarding, primary dashboard (light & dark if supported), core workflows, and tutorial/settings.

3. **Benefit-Grouped Feature Highlights**
   - Group features by user outcome rather than dumping file names or internal symbols.
   - Verify every claimed feature exists in the actual codebase before writing it.

4. **Download / Installation Matrix**
   - For mobile apps with GitHub Releases, link directly to `/releases/latest` and include an ABI/artifact table (e.g. `arm64-v8a`, `armeabi-v7a`, `x86_64`, `universal`, `.aab`, `SHA256SUMS.txt`).

5. **Developer Quickstart & Architecture**
   - Include exact prerequisites, clone/setup/build/test commands verified from `pubspec.yaml` / `package.json` / CI workflows, and a concise directory overview.

6. **Privacy, Security & Legal Links**
   - Link directly to `PRIVACY_POLICY.md`, `TERMS_AND_CONDITIONS.md`, and `LICENSE` (and Play Store / contribution docs if present).

---

## Screenshot Capture Runbook

Choose the safest method that produces real, crisp UI screenshots without exposing personal data.

### Method A (Recommended for Privacy-Sensitive / Finance Apps): Flutter Golden Screenshot Generator

Use a dedicated script under `tool/generate_screenshots_test.dart` (outside `test/` so CI doesn't break on OS font rasterization differences):

1. **Load Real Fonts & Material Icons**
   - Load every bundled app font weight with `FontLoader('<Family>')` so `flutter_test` does not fall back to Ahem rectangles.
   - Load `${FLUTTER_ROOT}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf` via `FontLoader('MaterialIcons')` so all Material icons render crisply.
2. **Seed Realistic Demo Data (Never Real User Data)**
   - Construct an in-memory database (`NativeDatabase.memory()`) and `SharedPreferences.setMockInitialValues({...})`.
   - Populate realistic, localized sample records (e.g. Kenyan payees, KES amounts, multi-category budgets, savings goals) with fixed timestamps so screenshots stay deterministic.
3. **Render at Phone Resolution & Export**
   - Configure `tester.view.physicalSize = const Size(824, 1830)` with `tester.view.devicePixelRatio = 2.0` (`412×915` logical dp), and reset in `addTearDown`.
   - Pump each screen/theme variant (`pumpAndSettle`), then export via `expectLater(find.byType(MaterialApp), matchesGoldenFile('../docs/screenshots/<name>.png'))`.
   - Run `flutter test tool/generate_screenshots_test.dart --update-goldens`.
4. **Visually Inspect Every PNG**
   - Open every generated `.png` with `read_file` and verify:
     - Real typography renders (no Ahem blocks).
     - Icons and SVG/raster brand badges render properly (no missing-glyph boxes).
     - Zero `RenderFlex` overflow stripes or clipped labels.

### Method B (Live Device / Emulator Capture)

When real device hardware effects or system sheets are needed (and no sensitive personal data is on screen):

1. Prefer `android screen capture --device <serial> --output docs/screenshots/<name>.png` or `adb -s <serial> exec-out screencap -p > docs/screenshots/<name>.png`.
2. Switch to a demo profile/account first—never capture real financial balances, phone numbers, or personal emails into git.
3. Resize or constrain display width in `README.md` (`width="230"`) so portrait captures do not dominate the page.

---

## Verification Checklist

Before finishing a README update, verify every item:

1. Every screenshot referenced in `README.md` exists on disk under `docs/screenshots/` and was visually inspected.
2. Every relative markdown link (`PRIVACY_POLICY.md`, `TERMS_AND_CONDITIONS.md`, `LICENSE`, workflow files) resolves to an existing file in the repo.
3. Badge URLs match the actual `git remote` owner/repo and workflow filename (`.github/workflows/<file>.yml`).
4. No real user credentials, personal balances, or gitignored secret filenames appear in screenshots or text.
