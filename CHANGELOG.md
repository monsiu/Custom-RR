# Changelog

All notable changes to **Custom RR** are documented here. Format loosely
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the
project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.6.0] - 2026-11-29

### Added

- **"Will a GSI work on my phone?" check.** The Treble & GSI page reads
  your phone's build properties on Android and tells you whether it supports
  Treble, its architecture, A/B or A-only layout, whether to flash from
  fastbootd, the minimum Android version to pick, and the image tag to look
  for (for example `arm64_bvN`).
- **Brand unlock warnings.** Phones the catalog does not cover now show
  whether their maker allows bootloader unlocking at all. Huawei, Honor,
  vivo and iQOO get a red "cannot normally be unlocked" note; OPPO, realme
  and Nokia get an amber note that unlocking is restricted.
- **Most-wanted ranking in the app.** If other people have asked for your
  phone, its card shows where it sits on the public most-wanted list and how
  many votes it has.
- **Tell me when my phone is added.** Switch it on from the request sheet and
  the home screen shows a card as soon as a catalog update covers your phone.
  The check runs on your phone; nothing is sent anywhere.

- **Carrier-locked bootloader warning.** On-device detection and per-model
  pages now flag Samsung US, Canada and US-prepaid models (model numbers
  ending in `U`, `U1`, `W`, or `SM-S…DL`) whose Snapdragon bootloader cannot
  normally be unlocked. A red banner appears when your exact model is
  detected, and an amber "some variants are locked" note on a device page
  whose international variant still unlocks, so you can tell before trying
  that no ROM or recovery can be flashed on that unit.

### Changed

- **Requests answer you first.** "Request it" is now **Add my vote**. It
  opens a sheet that says what you can try today (GSI, XDA, community
  builds), explains that a request adds a vote rather than guaranteeing a
  build, and only then opens GitHub. Phones that cannot be unlocked get the
  explanation without a vote button.
- **Device requests name the phone.** Requests now carry the brand, model,
  model number and codename in the title, so they can be answered even when
  a GitHub client drops the form.
- **Better device matching.** OnePlus 8, 8 Pro, 8T, 9, 9 Pro, 9R and Nord
  running stock OxygenOS, and the India POCO F5 (`marblein`), now match their
  catalog entries.
- **Dependency refresh.** Updated Flutter and Dart dependencies to their
  latest compatible versions (50 packages, including `cached_network_image`,
  `material_ui`, `sqflite`, `shared_preferences` and `url_launcher`).

## [1.5.0] - 2026-11-05

### Added

- **Catalog trust details and reporting.** ROM and recovery cards identify
  official or community listings; detail pages show freshness source and
  snapshot time and open a prefilled correction form.
- **Recent build alerts for saved devices.** An optional, on-device setting
  highlights ROMs or recoveries whose latest known build is from the past
  seven days.
- **More complete issue requests.** Device requests prefill known brand, model,
  and codename. Both issue forms ask for Android version and useful source
  links; ROM requests also ask for device model names and codenames.

### Changed

- **Crypto donations now available on Play.** Static donation addresses
  (BTC, ETH, BNB, XMR) no longer fall under Play's Cryptocurrency Exchanges
  and Software Wallets policy, so they're shown on every build, including
  Play. The Trocador swap-to-XMR button still links out to a third-party
  exchange, so it stays hidden on the Play build only. Dropped LTC and SOL
  from the donation list and refreshed the XMR address.

### Removed

- **Paid ROM build enquiries.** ROM build requests are no longer offered. Use
  GitHub Issues for catalog requests and issue reports so maintainers can
  triage them with the project.
- **Services page.** The "Work with Monsiu" services page, its home and About
  page cards, and the drawer entry pointing to it have been removed.

## [1.4.0] - 2026-11-01

### Added

- **What's new after updates.** The Play and F-Droid versions now show a short
  highlights sheet once after each update, listing what changed. The
  direct-download version keeps its fuller release-notes banner instead.
- **Custom ROM build enquiries.** A compact home banner and Services page let
  users ask about a device-specific ROM build, with detected manufacturer,
  model and codename included in the enquiry email.
- **Community help for unsupported phones.** The device suggestion flow now
  stays compact on Home and offers next steps for phones outside the catalog.

### Fixed

- **Device requests open their proper forms.** Request links stay in the app
  browser and preserve their issue-form labels on mobile.

## [1.3.6] - 2026-07-30

### Added

- **Better-timed "rate the app" ask on Google Play.** After the app has
  actually helped you (a couple of ROM or recovery downloads opened), the Play
  version now asks for a quick rating in a small bottom sheet, at most once a
  week, and never again once you rate or decline. A "Rate the app" shortcut
  also joined the app menu.

### Fixed

- **Device detection matches many more phones.** The "your device" card now
  recognizes vendor-prefixed codenames (an Infinix Note 30 reporting
  `Infinix-X6833B`), regional variants (a realme 7 reporting `rmx2151l1`),
  stock OnePlus names (`OnePlus6T` finds fajita), and unified family builds
  (a Redmi 8 reporting `olive` finds the shared `mi439` builds), instead of
  telling you the phone is not in the catalog.

## [1.3.5] - 2026-07-28

### Added

- **Find builds for devices not in the catalog.** When your phone is not
  listed, the "your device" card and the Find My Phone search now offer one-tap
  **Search XDA** and **Community builds** buttons (and the flash script
  generator gets a Search XDA button too), so you can track down unofficial
  builds, recoveries, and GSI guides for your exact model instead of hitting a
  dead end.

## [1.3.4] - 2026-07-28

### Added

- **Firmware source hint for Infinix, Itel and Tecno.** Brand and device pages
  for these budget brands now point to the HOVATEK forum, its firmware and
  flashing-tool indexes, and its online TWRP builder for firmware, recovery and
  unlock help, plus the Treble & GSI tab for running a custom build, since they
  rarely have a dedicated custom ROM.
- **iOS build for sideloading.** Each GitHub release now includes an unsigned
  iOS `.ipa` for AltStore and TrollStore users. It is not signed for a normal
  install; sideloading tools re-sign it with your own certificate.

### Changed

- **Cleaner card styling.** The highlighted callouts (Treble & GSIs and Flash a
  Custom ROM) and the "your device" suggestion card now use a solid color
  instead of a gradient, for a flatter, cleaner look.

## [1.3.3] - 2026-07-22

### Added

- **Sponsor on GitHub.** GitHub Sponsors is now offered everywhere you can
  support the app (the home support prompt, the About page, and the support
  dialogs), alongside Buy Me a Coffee, so you can back the project with a
  monthly or one-time contribution.
- **Rate the app.** A gentle, dismissible prompt on Google Play builds invites
  you to leave a rating, and a "Rate Custom RR" option is always available on
  the About page.

### Changed

- **Sharing points to Google Play.** "Share the app" now sends people to the
  Google Play listing instead of the GitHub repo.
- **About page tidied.** Removed the redundant Google Play status card and added
  a one-tap "Check for updates" that opens the Play listing.

### Fixed

- **Flash script generator is now brand-aware.** The generated steps match your
  phone's brand: Samsung uses Download mode with Heimdall or Odin (it has no
  fastboot), Xiaomi, Redmi and POCO include the Mi Unlock and anti-rollback
  warnings, Motorola and Sony include their unlock-code steps, realme and OPPO
  include the Deep Testing unlock, and other brands use the standard fastboot
  unlock. This replaces the old one-size-fits-all fastboot steps that could not
  work on some devices.

## [1.3.2] - 2026-07-22

### Changed

- **Play onboarding campaign retired in-app.** The home invite and tester
  thank-you cards are removed, and About now shows Google Play production status
  instead of testing prompts.
- **Google Play messaging updated.** Project docs now reflect production access
  status and point to the Play listing instead of beta opt-in instructions.

## [1.3.1] - 2026-06-21

### Changed

- **Community ROMs are easier to find.** The OpenDesktop community builds browser
  is now called "Community ROMs" and sits right under Custom ROMs in the menu, and
  the Custom ROMs screen has a clear shortcut to it at the bottom (still marked as
  unvetted, third-party builds, separate from the curated catalog).
- **Smoother Google Play sign-up.** The join page now has a QR code and
  copy / share buttons so you can invite others in one tap, plus a clear reminder
  that staying installed for about two weeks helps Custom RR reach the
  public Play Store.
- **Google Play early-access extras.** Early-access users see a short thank-you
  on the home screen, a new testers section on the About page (names shown after
  launch), and a note that this channel gets new builds about five days before
  the other channels (important fixes still go out everywhere at once).

## [1.3.0] - 2026-06-20

### Added

- **Community builds (OpenDesktop integration).** A new Community builds screen
  brings in thousands of community ROM uploads from OpenDesktop's Phone ROMs
  catalog, with search and sorting by downloads, newest, or rating. Each build
  shows the device codenames it targets, and listings are clearly marked as
  unvetted, third-party uploads that open on their original page.
- **Community builds on device and brand pages.** Every device page now shows
  the matching unofficial community builds for that exact model in their own
  section, with a clear "not vetted" warning and a shortcut to browse them all.
  Brand pages (for example Xiaomi) show the same section for the whole
  manufacturer.
- **AXP.OS added to the catalog.** Added AXP.OS, a privacy and security hardened
  AOSP / LineageOS ROM (the successor to DivestOS) with Slim and Pro flavors,
  covering Fairphone, Pixel, OnePlus, LG, Samsung, and Sony devices.
- **GSI / Treble mode in the flash script generator.** A new toggle generates a
  generic system image (GSI) flashing script for Treble devices, with the right
  steps for Samsung (Download mode, TWRP, then fastbootd) and other phones and
  tablets, instead of the recovery + ROM zip flow.
- **Full official TWRP device list.** The TWRP recovery page now lists the
  complete official TWRP device roster across dozens of brands, instead of an
  approximated list.
- **Brand logos on more device cards.** Many more device brands now show their
  real logo on the Devices grid instead of a generic placeholder.
- **Filter by your selected device.** The ROMs and Recoveries lists can now be
  narrowed to just the entries that match the device you have selected.
- **Socials in About.** The About page now has a Socials option that links to
  the project's Twitter / X, Telegram, and YouTube.
- **Join Google Play from the app.** A new home-screen invite, plus a
  step-by-step join page, explain how to enable early access on Google Play,
  get early builds, and help Custom RR reach the Play Store. The invite can be
  dismissed and stays available any time from the About page.

### Changed

- **Brand and ROM logos load from the online catalog.** Logos are now fetched
  from the project's online catalog and cached on your device, so new or
  corrected logos appear without an app update, and the app is a smaller
  download.
- **Faster, more reliable logo loading.** Logos are delivered through a content
  delivery network, so they load quicker and also reach networks that could not
  load them before, and updated logos are picked up automatically.
- **Smoother image loading.** A subtle shimmer placeholder now appears while
  logos and screenshots load, in place of a spinner or blank space.

### Fixed

- **Brand logo display.** A placeholder phone icon no longer shows through
  transparent brand logos on detail pages, and a missing logo now falls back
  cleanly to the generic placeholder.
- **Device chip layout.** Long device names no longer overflow their chips on
  the detail and device pages.
- **My Devices buttons.** Fixed cramped action buttons on the My Devices cards.
- **About in the menu.** Tapping About in the navigation menu now opens the
  full About page instead of a small popup.

## [1.2.0] - 2026-06-16

### Added

- **Community forum section in-app.** Added a new Community screen that links
  to GitHub Discussions categories (All discussions, Announcements, Q&A,
  Ideas, Polls, Show and tell) and keeps bug reporting separated in GitHub
  Issues.
- **Recent discussions and announcements.** The Community screen now fetches
  recent public GitHub Discussions, shows relative times, supports
  pull-to-refresh, and gives feedback if a discussion link cannot open.
- **Discord call-to-action on Community.** A new card at the bottom of the
  Community screen invites people to join the Discord for direct contact,
  release pings, flashing tips, and general community chat.
- **Socials in the About dialog.** The About dialog now has a Socials button
  that opens the project's Twitter / X and Telegram, replacing the old
  "Request a ROM or recovery" shortcut there.
- **Desktop donation thank-you feedback.** Linux, Windows, and macOS now show
  the same thank-you snackbar as Android after someone opens a donation option.
- **Expanded ROM screenshots.** PixelOS now shows its official screenshot
  gallery, and Paranoid Android now includes full-size phone screenshots
  alongside its official archived device image.
- **Localized Google Play listing.** The Play listing now has localized title,
  short description, full description, and feature graphic coverage for all
  configured Play Console languages.

### Changed

- **Community entry points.** Community is now reachable from app navigation,
  home actions, and desktop menu surfaces.
- **Desktop navigation polish.** The side rail scroll fade is longer, making
  overflow navigation feel less abrupt on desktop screens.
- **Store and project copy refreshed.** README, Play, and F-Droid-facing copy
  now match the current catalog more accurately: 18 maintained ROMs, 5
  recoveries, 500+ devices, UN1CA in place of AlphaDroid, and a remote catalog
  that can stay current without requiring an app update.

### Fixed

- **Android support wording.** README badges and requirements now correctly say
  Android 7.0+ / minSdk 24.
- **Screenshot quality and reliability.** PixelOS no longer relies on dead
  screenshot links, and Paranoid Android no longer uses dated feature slides or
  low-resolution thumbnails.

## [1.1.0] - 2026-06-13

### Added
- **New "Unofficial builds" section.** Community-maintained builds now sit in
  their own clearly labelled group below official projects, with an explainer
  and an info button that clarifies what counts as official vs unofficial.
- **AndyYan's LineageOS 21 pre-QPR2 GSI.** Added to the Treble & GSI page with
  direct download links and the XDA thread.
- **Galaxy S24 Ultra support.** Added two requested entries:
  - **LineageOS for S24 Ultra (Unofficial)** by josip-k, including builds,
    install instructions, source links, and screenshots.
  - **Dr.Ketan ROM**, the stock-based One UI ROM for the SM-S928B/DS.

### Changed
- **Channel-specific updater behavior.** Source builds keep the GitHub
  self-updater off by default, while GitHub release builds keep in-app updater
  support. F-Droid and Play builds rely on their store update channels.
- **Cleaner card wording.** ROM and recovery cards now use proper
  singular/plural labels (for example, "1 ROM" instead of "1 ROMs").
- **Recovery-only brand labels.** Brands with no ROM entries now show their
  recovery count instead of a "0 ROMs" label.
- **Privacy wording clarified.** The policy now explicitly separates website
  analytics from app behavior and confirms the app itself has no tracking.
- **LineageOS coverage refreshed.** The device list was synced from the
  upstream wiki, including newly supported devices.

### Fixed
- **Play manifest permissions.** Removed transitive media/storage permissions
  pulled in by an updater dependency that is not used in Play builds.

### Removed
- **ARK brand entry.** Removed the empty brand listing with no devices.
- **Duplicate 10.or/10or branding.** Consolidated into a single brand entry.

## [1.0.0] - 2026-06-07

> ## A major milestone: Custom RR reaches 1.0
>
> This is the big one. After a long 0.x series, Custom RR is now **stable**.
> The catalog, deep links, and data formats are settled, so the links and
> bookmarks you make today keep working tomorrow. It is one trustworthy home
> for custom ROMs, recoveries, root solutions, and GSIs, now across Android,
> Linux, Windows, and, new in this release, macOS.

### Added
- **Detects your phone (Android).** Open the app and it spots your device by its
  codename, then offers a one-tap jump to its page with every ROM and recovery
  that supports it. If your phone is not in the catalog yet, it points you to
  Treble & GSI and the device-request flow instead. Fully on-device: no network,
  no permissions, no tracking. Shows on the Home and "Find my phone" screens.
- **Request a ROM, recovery, GSI, or root solution.** You can now suggest a
  project to add to the catalog. The option lives in the in-app menu (and a new
  Help section in the desktop side bar), plus a quick prompt at the bottom of
  the Custom ROMs, Custom Recoveries, Root, and Treble & GSI lists.
- **Device codenames on ROM and recovery pages.** Each supported-device chip now
  shows the device codename next to its model name, so you can match a build to
  your exact phone at a glance.
- **Request a missing device.** If "Find my phone" turns up no match, you can now
  tap "Request this device" to ask for it to be added, with your search prefilled.
- **macOS desktop build.** Custom RR now ships a macOS app alongside the Linux
  and Windows builds, from the same Flutter source and catalog. It needs macOS
  10.15 (Catalina) or newer and runs natively on both Apple Silicon and Intel
  Macs. It is currently unsigned, so on first launch right-click the app and
  choose Open to get past the macOS security prompt.

### Changed
- **Back always keeps you in the app.** The system back button and the
  swipe-back gesture now go to the previous page when there is one, and when
  you are on a main list (Custom ROMs, Recoveries, Root, Treble & GSI, devices,
  and the rest) they take you to the app's Home page instead of dropping you
  out to your launcher. From Home, back still leaves the app as usual. On recent
  Android versions the swipe-back gesture also previews where you will land as
  you drag.
- **Refreshed download buttons.** ROM, recovery, and root pages now lead with
  a full-width download button as the clear main action, showing where the link
  points, with a matching "Find threads on XDA" button right beneath it. Both
  follow your Material You colours.
- **Treble & GSI safety notice moved up.** The flashing-risk disclaimer on the
  Treble & GSI page now sits at the top of the page, before the walkthrough,
  instead of at the very bottom.

### Fixed
- **More accurate freshness badges.** Custom ROM and recovery "last build"
  badges are now more trustworthy. crDroid, Evolution X, OrangeFox, and Project
  Infinity X update automatically from their official sources instead of a
  periodically-refreshed estimate, Project Infinity X now shows a freshness
  badge at all, and a few entries that were showing as newer than they really
  are (such as RisingOS Revived) now reflect their actual last build.

---

## [0.2.3] - 2026-06-05

### Changed
- **Detail header images sit below the status bar.** On ROM, recovery, device,
  and device model pages the header artwork no longer creeps up under the
  status bar; it always starts just beneath it.

### Removed
- The persistent badge row on the hidden easter egg screen. Unlocking still
  shows its brief pop-up; only the always-on badge strip is gone.

## [0.2.2] - 2026-06-01

### Added
- **Project Infinity X** catalog entry with a live device fetch from its
  `official_devices` repo. The device list is built by merging both the `16`
  and `master` branches (the `16` branch wins on conflicts), matching the
  official downloads page exactly at 94 devices.
- **Coming to Google Play and F-Droid.** Custom RR is on its way to both
  stores: the Google Play build is being uploaded for review, and the F-Droid
  listing is pending approval. The Google Play build leaves out the in-app
  updater and the crypto donation UI to meet store policy; updates come from
  the store itself. The GitHub build is unchanged and keeps the in-app updater.

### Fixed
- **ArtisanROM device list.** Removed the Galaxy Note10 series (not supported)
  and surfaced the Galaxy Note20 series (`c1s`, `c2s`), which the LineageOS wiki
  has no entry for, so the list now matches the maintainer's S10 / S20 / Note20
  coverage.
- **UN1CA device list.** Pinned to the 7 official devices from the project's
  downloads page (Galaxy A52s / A73 / M52 5G and the Exynos S21 series) instead
  of a broad "any modern Samsung phone" heuristic.

## [0.2.1] - 2026-05-30

### Fixed
- **F-Droid build compliance.** Reproducible-build and scanner fixes for the
  F-Droid pipeline, with no change to app behaviour:
  - Excluded the proprietary Google Play Core library (deferred-components
    `SplitCompat`/`SplitInstall`) that the Flutter embedding pulls in but this
    app never uses, plus a matching `-dontwarn` ProGuard rule.
  - Disabled the AGP dependency-metadata block (`dependenciesInfo`) so the APK
    no longer carries the extra signing block F-Droid's scanner rejects.
  - Hardcoded literal `versionCode`/`versionName` in `android/app/build.gradle`
    (kept in sync with `pubspec.yaml`) so F-Droid's update checker can read the
    version from each git tag.

### Added
- **Official screenshots for UN1CA and ArtisanROM.** UN1CA now ships the 7 official screenshots from its XDA release thread (home, lock screen, app drawer, quick settings, UN1CA Settings, UN1CA Updates, software info). ArtisanROM ships the 11 maintainer-supplied shots (Settings, Updater, Package installer). Both sets are bundled locally under `images/screenshots/` because the upstream hosts block hot-linking, so the catalog references them as asset paths instead of URLs.
- **Link chips on every detail page.** The clickable Website / GitHub / Forum chips previously only on the newest entries now appear on every ROM and recovery: LineageOS, crDroid, Pixel Experience, Evolution X, Paranoid Android, DotOS, Bliss, POSP, Voltage OS, Project Elixir, PixelOS, GrapheneOS, CalyxOS, /e/OS, DivestOS, DerpFest, TWRP, OrangeFox, RedWolf, PitchBlack, and SHRP.
- **Keyboard navigation for screenshots on desktop (Linux/Windows).**
  - Full-screen gallery: Left/Right (and Up/Down) arrow keys page through the shots, Escape closes. Clickable on-screen arrows were also added since desktop has no swipe gesture. Arrow keys are ignored while pinch-zoomed.
  - Detail-page screenshot strip: arrow keys scroll the carousel while the pointer hovers it (the strip grabs focus on hover and releases on exit, so it never captures keys page-wide).
- **F-Droid build variant.** New `--dart-define=FDROID_BUILD=true` compile-time flag (`lib/util/build_flags.dart`) that strips the self-update machinery for F-Droid distribution: no GitHub release polling on launch, no in-app APK download/install path, and no "Check for updates" UI. GitHub-release builds are unchanged (flag defaults off). Adds the F-Droid metadata recipe (`fdroid/io.github.monsiu.custom_rr.yml`) and fastlane listing assets (icon, phone screenshots).
- **Root section.** New top-level catalog category for Android root solutions, mirroring the Custom ROMs and Custom Recoveries sections. Reachable at `/roots`, with its own nav rail entry (shield icon), drawer tile, desktop menu shortcut (Ctrl+4), home page action, and home search hits. Initial entries:
  - **Magisk** (topjohnwu): the classic systemless root via boot-image patching, with modules and Zygisk.
  - **KernelSU** (tiann): kernel-space root for GKI 2.0 devices with per-app profiles.
  - **KernelSU Next** (KernelSU-Next/KernelSU-Next): community KernelSU fork with Magic Mount and broader non-GKI coverage.
  - **APatch** (bmax121): KernelPatch-based root that hooks the running kernel without recompiling it (ARM64 only).
  - **SukiSU Ultra** (SukiSU-Ultra/SukiSU-Ultra): KernelSU fork bundling KernelPatch Module (KPM) support and Magic Mount.
- Banner art for all five root projects (`images/magisk.png`, `images/kernelsu.png`, `images/kernelsu_next.png`, `images/apatch.png`, `images/sukisu.png`).
- Freshness wired up for each root entry: `tool/sync_freshness.dart` pulls the latest GitHub Release per project, with curated fallbacks shipped in `assets/freshness.json`.
- **UN1CA** catalog entry: salvogiangri's debloated, customisable One UI custom firmware for Samsung Galaxy devices, with full Galaxy AI, integrated OTA, EROFS, TrickyStore / PIF / HMA, and links to the Telegram channel, GitHub repo, and discussions.
- **ArtisanROM Quant** catalog entry: One UI 8 (Galaxy S25 FE) based custom firmware for Samsung Exynos 990 (S20 / Note20 series) and Exynos 9820 (S10 / Note10 series) devices, built on top of the ExtremeROM and UN1CA build system.
- Banner art for both ROMs (`images/un1ca.png`, `images/artisanrom.png`).
- Live freshness for UN1CA and ArtisanROM: `tool/sync_freshness.dart` pulls the latest build date from each project's GitHub Releases, with curated fallbacks in `assets/freshness.json`.

### Changed
- Screenshot rendering now handles both remote URLs (`CachedNetworkImage`) and bundled asset paths (`Image.asset`) in the detail-page tiles and the full-screen viewer, with neighbour precaching via `AssetImage` for local shots.
- Optimized every bundled image to shrink the app: oversized logos are downscaled to 720px and palette-quantized (pngquant), and the screenshots are recompressed (max width 1080, quality 82). The `images/` payload drops from ~20 MB to ~5 MB, cutting the per-architecture APK from ~42 MB to ~28 MB with no visible quality loss.

## [0.2.0] - 2026-05-29

### Added
- **Windows desktop build.** New `build-windows` matrix job in `release.yml` ships portable zips (`custom_rr-vX.Y.Z-windows-<arch>.zip`) with `Custom_RR.exe` plus the bundled MSVC runtime DLLs (`msvcp140.dll`, `vcruntime140.dll`, `vcruntime140_1.dll`) so users do not need to install the VC++ Redistributable.
- **arm64 desktop builds for Linux and Windows.** Both `build-linux` and `build-windows` now run as a `{arch: x64, arm64}` matrix on GitHub's native arm64 runners (`ubuntu-24.04-arm`, `windows-11-arm`), so the release page carries native binaries for Raspberry Pi-class boxes, Ampere servers, Asahi M-series Linux, Surface Pro X / Copilot+ PCs, and similar. (32-bit x86 desktop remains out of scope; Flutter does not build it.)
- **PixelOS** catalog entry with its full official device list, sourced live from `PixelOS-AOSP/official_devices`.
- **LineageOS coverage expanded** to every form factor on branch 20+ (phones, tablets, Android TV, set-top boxes).
- **RisingOS Revived**: new catalog entry for the community continuation of RisingOS, with SourceForge as both the download target and the live freshness source (RSS-based fetcher in `tool/sync_freshness.dart`).
- **Project Elixir warning**: detailed multi-paragraph warning covering the 2024 killswitch incident (wipes internal storage / SD / eSIMs on paywall-bypass detection) plus the closed-source obfuscated payload, paid Telegram / Patreon tiers, banning of critics, retaliatory OTAs, legal threats, and the eventual shutdown / migration recommendation (crDroid, Evolution X, DerpFest).
- **Defunct ROM section** on the ROMs page: ArrowOS, POSP, and RisingOS (original) join the existing list (AOSP Extended, MoKee, RR, Dirty Unicorns, Octavi OS, Havoc-OS) with archived status, last build date, and successor suggestions.
- **Clickable link chips** on every detail page (Telegram, GitHub, Discord, Matrix, forum, web, custom) sourced from a new `links` schema field in `assets/catalog.json`.
- **Per-entry `warning` field** in the catalog schema, rendered as an inline banner on the detail page.
- **XDA search reminder** popup on every defunct card click (first time only, suppression shared with the existing mobile reminder).
- `tool/check_defunct_activity.dart` and `.github/workflows/defunct-watch.yml`: scheduled job that watches ROM repos for inactivity and flags ones going quiet (ArrowOS, PotatoProject, RisingOSS added to the watchlist).
- `discord-notify` workflow: posts to a webhook on every published release (Python-based, safer payload handling, `@everyone` allowed mentions).
- `.github/workflows/sync-catalog.yml`: weekly job that runs the catalog sync and opens a PR if anything changed.
- SPDX license tag `SPDX-License-Identifier: GPL-3.0-only` in `pubspec.yaml`.
- README "Catalog sources" section crediting upstream data providers.
- Fastlane metadata stub under `fastlane/metadata/android/en-US/` for F-Droid / IzzyOnDroid ingestion.
- In-app privacy policy page rendered from the bundled `PRIVACY.md`.
- Crypto donation sheet improvements:
  - Long-press to copy.
  - QR code dialog per coin.
  - "Verify on explorer" button (mempool.space, etherscan, bscscan, solscan).
  - BTC Lightning footnote (`monsiutech@cake.cash`).
  - BNB Smart Chain address (also accepts ETH/USDT/USDC on BSC).
- Trocador AnonPay swap description so the checkout page shows context.
- "Monsiu Tech Solutions" link in About page opens https://monsiu.github.io/.
- README "Crypto donations" section listing all addresses out-of-band for donor verification.

### Changed
- **All GSI list links** now point to the maintained `TrebleDroid/treble_experimentations` wiki instead of the archived `phhusson` one.
- **TrebleDroid pitch** rewritten to credit it directly (no longer framed as "successor to phh-Treble").
- **Bulk ROM download URL refresh** across the catalog (crDroid, Evolution X, DotOS, BlissROMs, VoltageOS, DerpFest, and others) so every "Get builds" button lands on a live page.
- **Havoc-OS, ArrowOS, POSP, RisingOS (original)** moved to the defunct list.
- **PotatoAOSP** removed from the catalog entirely (project gone, no successor).
- **Buy Me a Coffee handle** updated to `monsiutech` everywhere (app, README, FUNDING.yml).
- **Defunct ROM cards** stretch to full width on phones (1 column under ~332 px, 2-4 columns above) so they match the live ROM list above.
- About page: Discord tile + compact-screen donation collapse, comma-style tweaks per project writing style.
- Donate copy: warmer tone, restated value, mention of one-off tips alongside the Silver / Gold tiers.
- Recoveries page: removed the now-redundant Treble hint banner.
- Device page: stronger GSI hint when no ROMs cover the brand; explicit GPL-3.0 license badge.
- Sitewide Discord invite migrated to `DqsAR42ATR`.
- Release artifacts (APK + Linux tarball) now include the version in the filename.
- README: license is now explicitly named (GPL-3.0-only).

### Fixed
- **RisingOS Revived 0.387 px catalog card overflow**: subtitle capped at 3 lines with ellipsis and tagline shortened.
- Donate nudge buttons no longer clip on narrow screens.
- `sync_catalog.dart` now includes PixelOS-only vendors (10or, etc.) in the manufacturer list, so the data-integrity test passes for brands not present in the LineageOS wiki.
- `sync_catalog.dart` trailing-comma lints.

### Removed
- **phh-Treble** entry (project archived; TrebleDroid wiki is now the canonical GSI index).
- **PotatoAOSP** catalog entry.
- Stale `arrowos` / `potatoaosp` / `risingos` curated freshness seeds.
- Unused `_GsiStatus.archivedIndexed` enum value.
- Stray `flutter_01.png` screenshot artifact (and added the pattern to `.gitignore`).

## [0.1.0] - Initial in-development release

- Catalog of custom ROMs and recoveries from upstream LineageOS wiki.
- Device → compatible builds picker.
- Deep links for every ROM / recovery / device.
- Material 3 adaptive layout, dynamic color, light/dark/system theme.
- Update checker against GitHub releases.
- Donation flow (BTC, ETH, BNB, SOL, XMR + Trocador swap).
- Bundled freshness data for the catalog.
