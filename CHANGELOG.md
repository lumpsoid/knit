# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.5.0] — 2026-12-16

### Added
- The **+** button in a collection opens an attach sheet with four modes:
  **Gallery** shows your recent photos in a grid (pick several and send them
  as one card), **File** browses the device or picks a file already in Knit,
  **Audio** records a voice note you can play back before sending, and
  **Connection** links to another collection or card. While you type a
  caption, the sheet grows into a full page.
- The link picker has a search field that finds collections and cards by
  name.
- The Connections view is redesigned: a header for the card or collection in
  focus, rows with previews and link counts, **⇄ N** to step into a row's own
  connections with a breadcrumb back, and filter chips (All, Links to,
  Linked from, Mentions).
- A collection's Connections also lists cards that mention its title without
  linking to it, quoting where the title appears, with a **Link** button.
- Removing a link in Connections offers **Undo**.

### Changed
- A link to a deleted card is a quiet "Deleted card" row at the end of
  Connections. **Clear** removes it at once, with Undo instead of a
  confirmation.
- Connections shows placeholder rows while it loads, and when there is
  nothing to show a card offers **Make a link**.

### Fixed
- The desktop app on Linux and Windows opens its database.
- The onboarding "generating" and "restoring" screens center their title.

## [0.4.0] — 2026-12-08

### Added
- **Share as file** can also write a collection as Markdown, a readable copy
  for other apps: one `.md` file, or a `.zip` with the photos and files in a
  folder next to it. Settled cards are struck through, emphasized cards are
  bold, and links are listed under their card. Knit does not import it back.

### Changed
- Backups and shared collections with lots of photos export and import
  without running out of memory or freezing the app: files are written and
  read in the background, and photos, audio and video are stored without
  recompressing. Saving a file on Android copies it in place instead of
  loading it whole.

### Fixed
- A backup no longer includes photos of deleted cards that were still
  waiting to be cleaned up.

## [0.3.1] — 2026-11-30

### Added
- Releases also ship a smaller APK for each phone architecture: `arm64-v8a`
  (most phones), `armeabi-v7a` (older 32-bit phones) and `x86_64` (emulators,
  x86 Chromebooks), next to the all-in-one APK. Keep updating with the same
  kind of file.
- Long cards in a collection show their first 12 lines, with **Read more**
  to open the whole card.

## [0.3.0] — 2026-11-30

### Added
- Card text in a collection is selectable: long-press to select and copy.
  While text is selected, a tap only clears the selection. The card actions
  sheet gets **Select** to start multi-select.
- Web addresses in card text show as links: tap to open, long-press to copy.
- Long notes: **Read** in the card actions sheet opens a card full screen,
  and long text opens in a full-screen editor (⤢) from the composer and Card
  Edit.
- **Split into cards…** cuts a long card at its blank lines, with a preview
  where you can merge parts back before splitting.

### Fixed
- The card actions sheet scrolls when its actions don't fit the screen.

## [0.2.0] — 2026-11-18

### Added
- Home: put collections in your own order. Long-press a collection →
  **Reorder**, then drag. Pinned and Recent keep their own order, new
  collections show up on top, and **Reset to recent** goes back to the
  latest-updated order. The order is kept on this device only, like pins.
- A test APK can be built on demand from GitHub Actions (the **APK** workflow).

### Fixed
- A collection's preview on Home could show the wrong newest card when two
  cards were added within the same millisecond.

## [0.1.1] — 2026-11-17

The first public release. Earlier private builds (1.0.x) are not listed.

### Added
- Collections: chat-style feeds of cards — text, links, one or more photos,
  audio messages and any file — with reorder, multi-select, move to another
  collection, and a docked, editable title header with an optional cover.
- Links between cards and collections, shown as chips, Connection cards and
  backlinks; the Connections view lists an entity's links out and backlinks,
  flags broken links, and suggests unlinked mentions.
- Settle (quietly recede) or emphasize cards; archive collections.
- Search across collections and cards, with filters (type, kind, settled,
  archived, "Linked to…") and a per-collection search.
- Outline of a collection's emphasized cards, and Present mode: a collection
  as slides that can follow links.
- Optional "Optimize size" for photos, with an EXIF toggle in Settings.
- Share a collection as a `.knitc` file (optionally with the collections it
  links to), and import one as a read-only collection you can copy.
- Backup and restore of your data and identity (the identity key sealed
  under a passphrase).
- Android: capture text, photos and files shared from other apps, and a
  home-screen widget that opens or quick-adds to a collection.
- A per-device signing identity (`nickname#fingerprint`); every change is a
  signed record in a local log.
- Settings → About shows the version with its commit hash.
- Signed Android APKs on GitHub Releases, each with its SHA-256 checksum.

### Changed
- The app id is now `io.github.lumpsoid.knit` on every platform, so this
  build installs beside a private 1.0.x build rather than over it. To carry
  your data across, make a backup in the old app and restore it in this one.
- Versions restart at 0.x for the public releases.
