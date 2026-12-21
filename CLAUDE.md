# Knit — repo guide for Claude

Knit is a **local-first** Flutter app (mobile + desktop) for capturing info as
**Cards** in chat-style **Collections**, woven together with neutral **Links**.
The source of truth is a local SQLite DB per device; a Go relay (out of scope
here) is an optional dumb router for sync/sharing. Full product + protocol spec:
**`docs/app_spec.md`** — it is the single source of truth; cite its `§` sections.

<!-- agent-kit:rules begin. Written by /repo-rules from agent-kit/conventions/agent-rules.md; edit it there, not here. Put repo-specific exceptions under "## Repo overrides" outside this block. -->
## Agent rules

These rules apply to every agent working in this repo. A rule under
**Repo overrides** elsewhere in this file wins over this block.

### Code

Follow @CODE-PRINCIPLES.md.
This repo's architecture: @ARCH-VIEW-CONTROLLER.md, bound to its stack by @ARCH-VIEW-CONTROLLER.flutter.md.
Design its interface by @DESIGN-PRINCIPLES.md.
Project-specific rules (stack, layout, gates, the reference feature) live in
this file, outside this block.

### Commits

[Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):
`<type>(<scope>): <subject>`.

- **type**: `feat`, `fix`, `refactor`, `perf`, `test`, `docs`, `build`, `ci`,
  `chore`, `revert`.
- **scope**: the module or feature touched, lower-case. Leave it out when the
  change has no single home.
- **subject**: imperative, lower-case, no trailing period, 72 characters at
  most.
- **body**: why, not what. Rationale, design decisions and gotchas go here,
  where they travel with the code.
- **breaking**: `!` after the scope and a `BREAKING CHANGE: <what>` footer.
- One logical change per commit, with its gate green.

### Branches

- Never commit to `main` directly. Start each piece of work on a new
  branch cut from an up-to-date `main`, named `<type>/<slug>`
  (`feat/offline-sync`, `fix/empty-queue`).
- To land, rebase first, re-run the full gate on the rebased branch, then
  merge with a merge commit:

  ```sh
  git rebase main
  # full gate, green
  git switch main && git merge --no-ff <branch> && git branch -d <branch>
  ```

- No squash merges, no fast-forward merges. Never push or force-push unless
  asked.

### Scratch

Logs, drafts, commit-message files and throwaway scripts go in `.scratch/`
at the top of the worktree you are in: git ignores it, and a
worktree-isolated agent is refused any path outside its worktree. Never in
`/tmp`, never in another worktree's `.scratch/`. Old files are swept daily
and the whole directory goes with its worktree, so anything worth keeping
belongs in a commit, a task or this file.

### Tasks

Tasks live in `git task`: native git objects under `refs/tasks/index`,
outside the working tree, so they can't be committed by mistake and they
travel between machines. Never put a plan, task list or handoff in the repo.
`agent-store` is for scratch and same-sitting notes only: it is
machine-local and swept, so nothing that has to last goes there.

- A track of work is one **meta task** titled `<track>: meta`, tagged
  `<track>` and `meta`, plus one **task** per unit of work titled
  `<track>-<NN>-<slug>` (`sync-03-conflict-ui`) and tagged `<track>`.
- `git task list -a -t <track> --json` lists a track; `git task show <id>
  --json` reads one. Read the meta task first. It is an index: open a task
  only when its "Open it for:" line says it holds what you need.
- Status is git-task's own (`open`, `doing`, `done`), never a line in the
  body. `git task list -s doing -t <track>` is the active task.
- A body is one field, and the last write wins when two machines edit it
  between syncs. To change it, write the whole new body to a file in
  scratch, then `git task edit <id> -F <file>`. One writer per
  task at a time.
- **Starting a task:** `git task start <id>`.
- **Finishing a task:** tick its acceptance criteria and add a Log line with
  the commit shas, then `git task done <id>`. In the meta, give its entry a
  one-line result and "Open it for:", and copy leftovers into
  **Follow-ups** tagged `(<NN>)`.
- A decision that crosses tasks goes in the meta's **Cross-task decisions**.
  A decision local to one task stays in that task.
- Durable facts (rationale, gotchas, API shape) go in commit bodies or this
  file, not only in a task. A track is finished when its tasks and then its
  meta are `done`. Never `git task gc` unless the user asks.
- `git push` does not carry tasks; `git task sync` does, and it pushes.
  Like any push, run it only when asked. Show the user every
  `kept ... discarded` line it prints: that is the only record of a lost
  edit.

Meta task (`<track>: meta`):

```markdown
**Context:** <why this track exists, in a paragraph>

Index only. Each task holds its own detail (`git task show <id>`).
Only decisions that cross tasks are kept here.

## References
- <design plan, fixture, external repo, doc> - <path or task id>

## Cross-task decisions
- <decision> - <why> (<who decided, date> if the user did)

## Tasks
1. `<id>` `<track>-01-<slug>`: <one-line result once done>
   Open it for: <what only that task holds>

## Not planned yet
<work the track will need later; add a task when it starts>

## Follow-ups
Open items left by finished tasks. Each names its source task.
- (<NN>) <item>
```

Task (`<track>-<NN>-<slug>`):

```markdown
Meta: `<meta id>` · Commits: <shas>

## Why
<what made this task necessary: the finding, bug or decision behind it>

## Goal
<the outcome, not steps>

## Decided
- <decision local to this task> - <why>

## Open (decide first)
- <question to settle before coding; move it to Decided once answered>

## Acceptance criteria
- [ ] <a concrete check: a test, a command and its output, an observed behaviour>

## Non-goals
<what this task leaves to which other task>

## Log
- <date>: <sha> <subject>; <what was learned>
```
<!-- agent-kit:rules end -->

## Status

The **sync core, persistence, the signed local write path, and the §8.6
read-side derivations are built and tested** (131 sync tests): merge-core + HLC,
the storages, the §7.1 canonical serializer + Ed25519 signing,
`SyncStore.create/edit/delete/reorder`, verify-on-apply, and the broken-link /
links-out / home-timeline derivations.

The **application is built** (on legacy patterns, see Architecture below) — seven features wired
through abstractions (252 tests total): **App Launch** (now `lib/app/startup/`: bring
the store up, then the first page), the **Onboard** identity ceremony (welcome → nickname → explain +
Generate → generating → reveal `nickname#fingerprint`, writing the signed
`profile` record), the **Timeline** (§4.1 home over `homeTimeline()`, with
inline collection create + open), the **Collection** screen (§4.2 —
chat-style feed, composer, "+"-block Connection card, per-card actions sheet, reorder
mode, long-press multi-select + move to another collection, header rename),
the **Connections** view (§4.4 — an entity's
links-out + backlinks as rich rows with filter chips, unlinked mentions, a
breadcrumb back-stack, and the §8.6.1 broken-link row with Clear + Undo), the **Card Edit** page (§4.3 — text +
image + per-card links incl. card→card), and the app-wide **sync indicator**
(§4.8/§6.6 — a calm app-bar marker over `pendingCount()`, shown only in the
Timeline app bar and read once when it mounts; it does not refresh after a
write). Two shared primitives back the write
path: `newUuidV7`
(`lib/core/ids/`) and `FractionalIndex` (`lib/core/ordering/`, the §8.7 card
position keys). Cross-page data uses the route-args carrier (cross_feature §2).
The lightweight **card reader** (§4.10) shows one long card's text full screen
(the Collection's Read); its Edit and Split return to the Collection page, which
runs them. It is not in the seven-feature count.
See `lib/app/` (composition) + `lib/features/`.

**Not yet built:** the rest of §4 and the relay. The reactive,
push-on-change refresh for the sync indicator is also deferred to the relay
(cross_feature §1 `ExternalSignalListener`). The app runs on the **in-memory
graph by default**; flip
`main.dart` to `AppConfig.prod` for the persistent sqflite graph (the §9.1
gate-5 persistence check needs it). Current work and next steps live in `git task`.

## Architecture

New UI code follows the architecture the rules block imports
(`CODE-PRINCIPLES.md`, `ARCH-VIEW-CONTROLLER.md` + its Flutter binding).

**Reference feature: none yet.** The existing features predate the
architecture: `timeline`, `collection`, `connections` and
`card_edit` use an FCIS contract (`package:fcis_core`,
described in `docs/architecture/*.md`), and the rest use an earlier lightweight
controller + `ChangeNotifier` pattern. Neither is a model for new code. The
git-task track `vc-arch` (meta `61e7c0`) migrates them feature by feature. No
feature is named the reference yet, not even a migrated one, until the code
is up to the principles. `profile` moved first (`lib/features/profile/`:
flat files, a concrete `ProfileRepository` over the `AppGraph`,
controller tests over `SyncStore.inMemory()`); later migrations build on it.
`onboard` then moved `Profile`, `Nickname` and `ProfileRepository` (with its
`create`) to `lib/shared/identity/`, which both use.
`collection_edit` followed, with the first shared module, `lib/shared/collections/`
(`CollectionsRepository`, below). `share_capture` and `collection_widget`
moved their processes to `lib/shared/incoming_share/` and
`lib/shared/collection_widgets/` and their gates to `lib/app/incoming/`.
`Dependencies.collectionRouteArgs` and `Dependencies.timelineChannel` are
temporary: the gates reach the unmigrated Collection and Timeline through
them until those migrate (vc-arch 18, 15).

The scaffolding migrated features use: `lib/core/result.dart` (the plain
sealed `Result`/`Ok`/`Err`; `result_dart` stays until nothing uses it),
`lib/app/dependencies.dart` (`Dependencies`, built once in `main.dart`),
`lib/app/router.dart` (go_router, behind `MaterialApp.router`) and
`test/fakes/`. go_router is adopted gradually: the router maps `/` to the
launch page, `/onboard`, `/timeline` (a root, not migrated) and each migrated
page; unmigrated pages keep `Navigator.push` on top until their turn. Until
`AppStartup` is ready the router redirects every path to `/`, then `/` to the
first page; nothing goes back to `/` after launch. Every other
root swap goes through `context.go`: a path pushed over a root that
`Navigator.pushReplacement` swapped is lost and `/` is rebuilt; a path
pushed from a `Navigator` page lands above it and pops back to it
(`test/app/router_mixed_navigation_test.dart`). Another feature reaches a
migrated page through its `<Feature>Route.path` file only. An unmigrated page
a migrated one opens gets a route too, taking its id from the path: Card
Edit's `/cards/:id/edit` (`CardEditRoute`, which the Media overview opens) reads
the card through `CardEditTargetRepository` into the same input the Collection
page still writes to its carrier, until Card Edit reads its own (vc-arch 17);
the Collection's `/collections/:id?card=` (`CollectionRoute`, which Search
opens) is `CollectionByIdPage`, which writes the carrier, then shows the page
(vc-arch 18).

## Conventions

- **DB package is `sqflite`** (not Drift). `sqflite_common_ffi` is a dev dep so
  the few real-DB tests run on desktop/CI. Most tests use the in-memory impls.
- **Releases:** `scripts/version.sh bump X.Y.Z` → `scripts/release.sh`
  (`docs/maintaining.md`).
- **HLC is integers compared by a comparator, never string-sorted.** The only
  intentional string ordering is `position` (fractional index) in card feeds.

## Layout

### `lib/core/storage/` — backend-agnostic storage primitives (shared)
- `domain/` — `StorageContext` (+ `NoOpStorageContext`), `UnitOfWork` (+
  `NoOpUnitOfWork`). Interfaces carry no DB type.
- `infra/sqflite/` — `SqliteStorageContext` (wraps a sqflite `DatabaseExecutor`)
  and `SqfliteUnitOfWork` (real transaction — the one-txn crash-safety seam,
  §6.8/§8.5).

### `lib/sync/` — the client-side merge/apply engine + HLC (pure Dart core)
- `hlc.dart` — `Hlc` value type + comparator; `DeviceClock` (`localTick`,
  `observe`); skew guard `exceedsSkew` + `kMaxSkewMs` (§6.1/§8.1–8.3).
- `snapshot.dart` — `Snapshot` (parsed/verified entity op: envelope + separate
  card placement clock + `content` map); `EntityType`; `fromPayload`;
  `withPlacementFrom` does the §7.6 content+placement overlay.
- `merge.dart` — `compareContent` / `comparePlacement` comparators, `merge()`
  (per-entity LWW, delete↔edit resurrect, card blend), and the in-memory
  `Projection` store (`apply`/`replay`/`feed`) (§6.9/§8.5/§8.7/§8.9).
- `engine.dart` — `MergeEngine`: the pure in-memory apply path (skew → clock →
  merge) + `ApplyOutcome` (`applied`/`deduped`/`quarantinedSkew`).
- `sync.dart` — barrel for everything above + the storage layer.

### `lib/sync/storage/` — sync persistence (abstracted: sqflite + in-memory)
- `change_log/` — the durable signed-op log (§6.6). `ChangeLogSchema`,
  `PersistedOp` (row model + `OpKind`/`SyncOrigin` enums, `fromDb`/`toDb`,
  `toSnapshot`), `ChangeLogStorage` interface (incl. the entity-scoped
  `readForEntities` / `deleteForEntities`); sqflite + in-memory impls.
- `device_clock/` — the single-row device HLC (§6.7). `DeviceClockSchema`,
  `DeviceClockStorage` (`load`/`save`/`clear` an `Hlc`); both impls.
- `projection/` — the materialized entity tables (§6.3/§6.4). `EnvelopeColumns`
  + the five entity schemas + `ProjectionTables`; `ProjectionStorage`
  (`get`/`getMany`/`upsert`/`readAll`/`feed`/`feedPage` (newest-first keyset
  page)/`backlinks`/`linksOutOf`/`backlinksTo`/
  `liveCardsIn` (batched)/`deleteMany`/`clear`);
  `ProjectionRowMapper`
  (`Snapshot` ↔ typed row); both impls.
- `sync_store.dart` — `SyncStore`: the persistent orchestrator tying all three
  storages to the merge-core through a `UnitOfWork`. `applyRemote` (dedup → skew
  → one-txn: merge + persist projection/log/clock, §8.5), `rebuild` (§8.9),
  `open` (restore clock). `SyncStore.inMemory()` wires the in-memory impls for
  dev/tests. `open({ensureSchema, provisionIdentity})` — prod lets the migrator
  own the schema and defers identity to onboarding; `hasIdentity` /
  `provisionIdentity` are the onboarding gate + the explicit "Generate" step.
  Collection share by file: `shareSet` (a collection's winning signed ops +
  its authors' profiles), `purgeCollection` (an imported collection's rows
  *and* log ops in one txn, so rebuild agrees; refuses an own one) and
  `forkCollection` (a `ForkPlan` as own entities in one txn) and `splitCard` (the card
  keeps its id and first part; the new cards in one txn).
- `share/` — the pure halves of that: `ShareScope` (which entities a
  collection's share covers), `ShareSetSelector` (content + placement winner
  per entity, by the merge comparators), `ShareSet`, `ForkPlan`.

### `lib/sync/storage/derivations/` — read-time derivations (§8.6, pure)
- `broken_link.dart` (`BrokenLinkResolver`, §8.6.1/2), `home_timeline.dart`
  (`buildHomeTimeline` → `CollectionSummary`/`CardPreview`, §8.6.3; a
  preview's `linkTarget` is attached by the Timeline reader, below),
  `collection_hubs.dart` (`buildCollectionHubs` → `CollectionHub`, §8.6.4: the
  live collections linking to each one), `link_pairs.dart` (§6.4 one link per
  pair: `LinkPair`, `isDuplicateLink`, `distinctLinks` keeps the oldest of
  duplicates, `countLinks`, `countBacklinks`). Never synced/signed; surfaced via
  `SyncStore.linkStatus` / `linksOut` / `homeTimeline` / `collectionSummaries`
  (just some home rows, batched) / `collectionHubs`. Every `SyncStore` link read
  (`linksOut`/`backlinks`/`linksOutOf`/`linkCounts`/`backlinkCounts`/hubs)
  goes through
  `distinctLinks`; `SyncStore.createLink` is a no-op on a linked pair and
  `deleteLink` deletes the pair's every duplicate (one txn each).

### `lib/app/` — composition root (composition.md)
- `app_config.dart` — immutable `AppConfig` graph selector (`AppEnvironment`
  prod/dev, §2). `app_graph.dart` — the `AppGraph` cell startup populates.
  `composition.dart` — `resolveGraphInitializer(config, graph)`.
  `dependencies.dart` — `Dependencies.production(config)`, the app-scope modules migrated
  features get (the `AppGraph`, `AppStartup`, `ProfileRepository`, …).
  `startup/` — `AppStartup` (a `ChangeNotifier`, sealed `StartupRunning | StartupFailed |
  StartupReady(destination)`, guarded `start()`) owns the launch order: the
  `GraphInitializer` boundary (`SqfliteGraphInitializer` / `InMemoryGraphInitializer`,
  `Result`, binding store and blobs together), then the pure `LaunchDestination.of`
  (identity + profile → timeline, else onboarding). `LaunchPage` is the splash with Retry;
  the router's `refreshListenable` + `redirect` wait on it. `router.dart` — `buildRouter`, the
  go_router config; `KnitApp` builds it once.
  `schema/knit_migrations.dart` — the `package:sql_migrator` v1 baseline for the
  prod sqflite graph.

### `lib/core/ids/` + `lib/core/ordering/` — write-path primitives (shared)
- `ids/` — the `IdGenerator` port (`newId()`) for minting time-ordered TEXT ids
  (§6.1), with `UuidIdGenerator` (the `package:uuid` v7 impl) in the same dir;
  the write repos inject it. A profile is the exception (its id is the pubkey).
- `ordering/fractional_index.dart` — `FractionalIndex.between/keyAfter/keyBefore`,
  the §8.7 lexicographic card position keys (the one intended string ordering),
  pure; the Collection updater computes positions with it.

### `lib/core/` — presentation glue (shared, non-sync)
- `fcis_flutter/` — `ValueListenableStateHolder` (fcis_core `StateHolder` ↔
  `ValueNotifier`, fcis.md §6.8). Logging uses `package:logging` directly — it
  is itself the seam: shells take an **injected** `Logger` (the module defaults
  it to `Logger('knit.<feature>')`, tests pass their own), logging catches as
  `severe`; `main.dart` drains `Logger.root.onRecord` to the console (other
  consumers can subscribe to react).
- `files/` — files in and out, by path: the `FileDeliveryPort` (share_plus) /
  `FileSavePort` / `FileSourcePort` (file_picker) over `OutgoingFile` (a
  path), shared by the backup and the collection share. Android Save is
  `MethodChannelFileSavePort` (`knit/file_save`, Kotlin `FileSaveChannel`),
  which copies the file in chunks on a background thread; desktop is
  `FilePickerFileSavePort`. `ScratchSpace` (`DirectoryScratchSpace`) gives
  an empty temp dir per purpose; `sweep()` at app start deletes every `knit-*`
  dir earlier runs left (a shared export, a crash), and a save deletes its
  export file. `LogArchive`, the signed-log zip layout
  (manifest + `log.jsonl` + `blobs/<hash>`) both codecs use, streams
  `write` / `read` on a background isolate: blobs come from files, and a
  read stages each one in the scratch dir. `ArchiveCompression.stores(mime)`
  stores photos, audio, video and zip-style containers (method 0) and
  deflates the rest. The file format is unchanged.
- `ownership/` — `CollectionOwnership.of(createdBy, me)` (own vs imported,
  read-only) and `ArchiveTarget` (signed vs local archive). The one place
  keys are compared; controllers, updaters and repositories ask it.
- `notes/` — pure long-note rules: `NoteSplitter` (cuts at blank-line runs;
  `canSplit` = 2+ parts), `SplitPlan` (merge neighbours back; `pieces`), `LongText`
  (`wantsEditor`: 5+ lines or 280+ chars; `feedLines` (12): the feed cut;
  `wordCount`).
- `text_editor/` — `FullScreenTextEditor` (edits a caller-owned
  `TextEditingController` in place; pops `true` for its action) and `ExpandTextButton`
  (⤢, shown once `LongText.wantsEditor`). The composer sends from it; Card Edit's Done
  returns to the field.

### `lib/features/<feature>/` — features
- `domain/` (ports + models + failures) + `infra/` (impls over `AppGraph.store`)
  + `presentation/`. In the lightweight features, `presentation/` holds just
  `<feature>_controller.dart` · `<feature>_state.dart` (ChangeNotifier) ·
  `<feature>_page.dart`. In FCIS features (fcis.md §4–6.8), it holds state · action · effect ·
  ui_effect · updater · shell · loop · controller · module · scope · page.
  FCIS-built: `timeline`, `collection`, `connections`, `card_edit`.
  Per-feature **narrow** ports return
  `Result` (result.md §9). `collection` adds a `*_route_args.dart` carrier
  (cross_feature §2) the Timeline writes and the Collection page reads;
  `connections` (§4.4, design `design/connections/connections.html`) adds a
  second carrier the Collection page writes (card or collection focus) and the
  Connections page reads. Under a `ConnectionsFocusHeader` (Open) it lists
  Links to + Linked from as rich rows (`ConnectionCardRow` /
  `ConnectionCollectionRow` over `ConnectionRowFrame`, previews read in batches
  by the shared `EndpointPreviews`, link counts included). A row tap opens the
  entity in its collection (`CollectionOpening` → the Collection carrier, a card
  focused); the "⇄ N" `LinkCountPill` drills in (`ConnectionTapped`), and
  long-press or ⋮ opens `ConnectionRowSheet` (Open · Show its connections ·
  Remove). `ConnectionsFilterChips` (All / Links to / Linked from / Mentions,
  only non-zero counts) is the pure `ConnectionsFilter` + `ConnectionsFilterCounts`
  (`FilterChosen`; drilling or a crumb resets to All). A removable row
  (`ConnectionItem.removable`: a live link from an own source, by
  `CollectionOwnership`) → Remove (`RemoveLinkEffect`) → a
  `ConnectionsLinkRemovedUiEffect` snackbar whose Undo re-links the `LinkEnds`
  (`RestoreLinkEffect`). A §8.6.1 broken link is a calm dashed
  `BrokenConnectionRow` ("Deleted card"), sorted last; its Clear deletes at once,
  no confirm (`ClearLinkEffect`), and `ConnectionsLinkClearedUiEffect` offers
  the same Undo. A collection focus then loads "Mentioned in, not linked"
  (§8.6.5) as a second step: the narrow `MentionReadRepository` reads the corpus
  (like Search), the pure `UnlinkedMentionFinder` picks the own cards elsewhere
  naming the title without linking, and each `UnlinkedMention` carries a quoted
  window of the text with the title's span (`matchStart`/`matchEnd`) that
  `MentionRow` highlights; Link writes through `LinksRepository` and the
  row flashes once in Linked from. The in-state breadcrumb back-stack is
  `ConnectionsBreadcrumb` (chips, back steps one back); each new focus shows
  `ConnectionsSkeletonRow`s, and no links and no mentions `ConnectionsEmptyView`
  (a card focus offers Make a link → the link picker, `MakeLinkEffect`).
  The sync marker (§4.8/§6.6) is no feature: `lib/shared/sync_status/`'s
  `SyncStatusRepository` caches the sealed `SyncStatus` (`Unknown | Known(pending) |
  Unavailable`) over `pendingCount()`, streams it (`watch()`) and re-reads on `refresh()`
  (deduped). `lib/ui/sync_status_marker.dart` draws it. Only the Timeline app bar shows it,
  through the temporary `SyncStatusMirror`; the page refreshes it when it mounts and on a
  tap — writes do not refresh it.
- `collection` page widgets live in `presentation/widgets/` (one concern per
  file, each taking only the fields it renders). `CollectionFeed` owns the
  feed's view state: the animated-list mirror, scroll, older-page paging and
  the focus reveal. The composer is a lightweight sub-controller inside this
  FCIS feature: `CollectionComposerController` + `CollectionComposerState`
  hold the staged attachments, the recording and the attach sheet's mode
  (`AttachMode`) and Connection target. `CollectionController.composer`
  exposes it. A send reaches the loop as
  `ComposerSubmitted(text, image/file/audio)`.
- `collection` "+" attach sheet (§4.2, design `design/attach/attach_sheet.html`):
  `AttachSheet` (`widgets/attach_sheet.dart`) is a modal over the composer
  state: the mode's body above an `AttachModeRow` (Gallery · File · Audio ·
  Connection), which an `AttachCaptionBar` replaces once
  `hasAttachSelection` holds. The caption field is the composer's own
  `TextEditingController`; over photos the bar is `AttachPhotosBar` (pills,
  thumbnails only for staged photos without a `galleryId`). Focusing the caption (`captionFocus`, owned by the page) turns the sheet into a page:
  one `AnimationController` grows it into the status bar (the route has `useSafeArea: false`
  and a transparent background; the sheet paints its own corners, squared at the top, and
  an `AnnotatedRegion` styles the status bar while it lies under it) and swaps the handle
  for a back arrow; back with a selection asks to discard (`PopScope`; the sheet is shown
  with `enableDrag: false`, whose pop would skip it), and Discard
  (`discardAttachSelection`) pops `true` so the page refocuses the composer.
  Switching mode drops the selection; a recording
  locks the row (`attachModeLocked`), and dismissing mid-recording cancels it.
  Gallery is `AttachGalleryGrid`: the library's recent photos (images only,
  60 a page) behind the `GalleryPort` (`PhotoManagerGallery` on Android/iOS,
  `NoGallery` on desktop), asked for on every open and every return to Gallery; the list is relisted without emptying (`showGalleryFirstPage` keeps an unchanged one) and cells start from `readGalleryThumbnail`. A tap reads the original
  into a `StagedImage.galleryId`, numbered by its place among the staged
  photos. Without access it is `AttachGalleryTiles` (Camera + system picker,
  "Allow access" once denied). File `AttachFileOptions`: Browse device, then "Already in Knit" through the
  narrow `RecentFilesReadRepository` (live `kind=file` attachments) and the
  pure `RecentFiles.pick` (newest first, one per content hash, 20); a pick
  stages the bytes read back (`pendingFileFrom`); a row names
  its collection (`RecentFile.collectionTitle`). "Photo as file"
  (`pickPhotoAsFile`, `FilePickerPort.pickFile(imagesOnly:)`) and stored picks
  stage `asFile`, sent as `ComposerSubmitted.keepAsFile` → a file card
  whatever the mime. Audio `AttachAudioPanel`
  (timer + waveform over `AudioRecorderPort.levels()`; the staged clip plays
  through `AudioPlayback.toggle(UnsavedClip(...))`), Connection the
  embedded `LinkPickerView` (`lib/ui/link_picker/`).
- Several images on one card (§4.2): a nullable, synced
  `card.more_attachment_ids` (v8 migration) holds an image card's further
  images after `attachment_id`, joined by "," (signed payloads carry strings
  and ints only). `CardSchema.attachmentIdsOf` lists every attachment a card
  points at; share scope, purge, fork and delete-GC all go through it.
  The composer stages several photos (`ImagePickerPort.pickImages`, the camera
  adds one) as `StagedImage`s and sends them as one image card.
  `FeedCard.imageIds` feeds `CardImageGrid` (2 / 3 / 2×2 with "+N") and the
  viewer. Card Edit adds photos (`setCardImages`) and removes any one
  (`RemoveImageRequested`); the media overview (`MediaPhoto`) and slides
  show each image. The relay web snapshot still publishes the first image.
- `collection` composer "Optimize size" (§4.2, opt-in per staged photo): the
  pure `ImageOptimization` rules (`lib/core/attachments/domain/`) and the
  `ImageOptimizerPort`, realized by `PackageImageOptimizer` (pure-Dart
  `package:image` on a background isolate): fit 1600×1200, keep EXIF unless the
  Settings `AppPreferences.keepPhotoMetadata` toggle is off (main wires it in as
  a getter). The composer optimizes when the chip turns on, as a visible phase
  (dimmed thumbnail, "Optimizing photo…", send spinner; chip off cancels), and
  sends the smaller copy.
  Card Edit's **Optimize** (image cards) runs the same port over the stored
  image (`OptimizeImageEffect`) and swaps in the copy as a new attachment.
- `collection` app bar: `CollectionHeaderBar` is the title card, docked. A
  `TitleMorphLink` (`widgets/title_morph.dart`) ties the card's name
  (`TitleMorphSource`) to the bar's slot (`TitleMorphTarget`). The
  `TitleMorphFlight` overlay paints the name flying between them, and
  `TitleMorphReveal` fades in the bar's surface, cover thumbnail and
  Connections button. All of it reads positions at paint time, and the feed's
  header sliver reports every layout through `onHeaderMoved`.
- `collection` multi-select (§4.2): `CollectionState.selectedCardIds` (a
  non-empty set *is* selection mode). Move loads targets through the narrow
  `CardMoveReadRepository`, reads the target's tail, and the updater appends
  the cards after it (feed order) → one `SyncStore.moveCards` transaction
  (content + placement on one stamp, §8.4). `CollectionCardsMovedUiEffect`
  shows the snackbar whose "Open" writes the Collection carrier.
  The picker's "New collection" row grows into the shared
  `showNewCollectionBar` line; sending creates the target
  (`CreateMoveTargetEffect`, `CollectionWriteRepository.createCollection`)
  and moves into it as an empty tail. A title like an existing target
  offers "Move there" instead.
  The actions sheet's **Move to collection…** (`CardMoveRequested`) opens the
  same flow for one card: the picker moves `CollectionState.moveCardIds` (the
  selection, or that card), so it never enters selection mode.
  **Link to…** opens `LinkPickerSheet` with `LinkSelection`
  (`CollectionState.linkSelection`; per card the `LinkSource` rule, no ✓).
  `SelectionLinkRequested` → `LinkCardsEffect` (the updater keeps only the
  cards `sourcesFor` allows) → `LinksRepository.linkAll` →
  `SyncStore.createLinks` (one transaction; skips linked pairs and repeats)
  → `CollectionCardsLinkedUiEffect` ("Linked N cards", N = links written).
- `collection` Outline (§4.2): the ⋮ sheet's **Outline** lists the emphasized
  cards as headings (the `SlidePlanner` meaning). `OutlineRequested` reads the
  whole feed through the narrow `CollectionOutlineReadRepository`, and the pure
  `CollectionOutline` picks the entries and their one-line labels into
  `CollectionState.outline` (`CollectionOutlineSheet`). A tapped row is
  `OutlineEntryChosen`: it sets `CollectionState.focus` (a `FeedFocus` with a
  serial, which the search-hit entry now sets too) and, for an unloaded card,
  reloads `FeedWindow.through` it. `CollectionFeed` reveals each new focus once
  its card is loaded. Imported collections offer it too.
- Collection split (§4.2): actions sheet / reader **Split into cards…** → `SplitCardSheet`
  (`SplitPlan` preview) → `CardSplitRequested` → the updater chains positions between the
  card and the next loaded card (`FractionalIndex.between`), new parts' kinds by
  `CardKind.forText` → `SplitCardEffect` → `CollectionWriteRepository.splitCard` →
  `SyncStore.splitCard` (the card keeps its id + first part; new cards in one transaction)
  → `CollectionCardSplitUiEffect` (`count` = total cards made, new + original).
- Collections as hubs (§3, read-side only, no new field). `collection` feed:
  the pure `ConnectionCard.targetOf` (`lib/shared/cards/`) picks a card whose
  whole purpose is linking to a collection or a card (no attachment, one link
  out, text blank or one short label line). `FeedCard.linkTile` is the sealed
  `LinkTile`: `CollectionLinkTile` or `CardLinkTile`. The read repo batches
  `linksOutOf`, then `collectionSummaries` for collection targets and
  `getMany` (cards, their collections, file names) for card targets.
  `CardBubble` draws `CollectionLinkTileView` / `CardLinkTileView` over the
  shared `LinkTileFrame` (image via the image cache). A tap follows
  `LinkTile.openFrom(here)`: `RevealCardHere` dispatches
  `CardRevealRequested`, `OpenLinkedCollection` writes the Collection carrier
  (with `focusCardId` for a card) and pushes. A deleted target gets no tile.
  A tile's `archived` (target collection, or target card's) draws the frame's
  muted "Archived" marker.
  Timeline: the narrow `TimelineHubReadRepository` (`collectionHubs`) fills
  `TimelineState.hubs`; the row's "in:" line is `TimelineHubLine` (two names,
  then "+N"). `CardPreviewLabel` (`lib/core/previews/`) is the shared
  newest-card preview text; its `linkTo` is the one "→ Trips" label (Home
  preview and link chips). `SyncStoreTimelineRepository` attaches a
  Connection card's target to its `CardPreview.linkTarget` (one `linksOutOf`
  read, one `getMany` of the target cards) through the pure
  `TimelineConnectionPreview` (`ConnectionCard.targetOf` again); a gone target
  keeps the generic label.
- Link chips + backlinks badge (§4.2). The read repo reads `linksOutOf` and
  `SyncStore.backlinkCounts` once for the whole page (the collection's own
  count rides along). `FeedCard.linkChips` is the card's links out as the
  pure sealed `LinkChip` (`domain/link_chip.dart`: `CollectionLinkChip` /
  `CardLinkChip` / `BrokenLinkChip`; `LinkChip.allOf` gives none when a tile
  stands for the link, live targets first). `LinkChipRow` caps them at 2 plus
  "+N". `FeedCard.backlinkCount` feeds the "← N" `CardBacklinksBadge`. The
  page draws both in `CardLinkChips` (wrap + ellipsize, no shadow) and
  follows a tap through `LinkChip.openFrom`; `ShowCardConnections` (broken,
  "+N") opens the card's Connections. Multi-select's `IgnorePointer` makes
  them inert; reorder rows don't draw them.
- Connection card (§4.2/§6.4): the "+" attach sheet has no URL link block; a
  bare http(s) URL sent from any composer becomes a link card
  (`CardKind.forText`). Its **Connection** mode embeds `LinkPickerView` with
  the `NewConnection` pick (a collection, never this one, or any card
  via drilling); the chosen target is the selection, and send →
  `ConnectionCardRequested(kind, id)` →
  `AddConnectionCardEffect` → `CollectionWriteRepository.addConnectionCard` →
  `SyncStore.createLinkedCard` (text-less `kind=link` card + its `link`, one
  transaction); the shell records a collection target as a link recent. Card
  Edit carries the card kind (`CardEditRouteArgs.initialKind`), and the pure
  `CardTextEdit` lets a Connection card (either target) save a blank label
  (→ `kind=link`, no text) and turns a label into a text card.
  Composer text typed before "+" → Connection rides in the request
  (`composerText`); the pure `ConnectionCardText` makes it the card's label
  (`kind=text`; blank or a bare URL ⇒ none). The shell pushes
  `CollectionComposerTextUsedUiEffect` only after the card is saved, and the
  page then clears the input.
- Settled cards (§3.3): a nullable, synced `card.settled_at` (v5 migration),
  written by `SyncStore.setCardsSettled` on the content clock. The domain's
  `SettleChange` decides settle vs unsettle (all settled → unsettle). The
  Collection offers it in the actions sheet and the selection bar, and Card Edit
  as a toggle. A settled bubble is drawn by `SettledPalette` (`lib/core/settled/`):
  receded toward the page, greyed and faded, no tint, with faint
  `SettledRootsPainter` roots seeded by the card id. There is no
  strikethrough. The Timeline mutes a settled newest card's preview.
- Emphasized cards (§3.3) are settled's opposite: a nullable, synced
  `card.emphasized_at` (v7 migration), written by `SyncStore.setCardsEmphasized`.
  The two marks are exclusive: each write nulls the other in the same op. The
  domain's `EmphasisChange` follows the `SettleChange` rule. Same three entry
  points as settle; the bubble gets a warm-amber frame and a blur-free halo from
  `EmphasizedPalette` (`lib/core/emphasized/`). Feed only: home and search
  ignore it.
- `search` (§3.2/§4.1, migrated, flat; `/search`, `SearchRoute`) runs on submit.
  `SearchController` (sealed `SearchState`: `SearchIdle | SearchLoading | SearchFailed |
  SearchReady(documents, hits)`, each carrying the session's filter and scope) over the
  concrete `SearchRepository`, which flattens live collections and cards into
  `SearchDocument`s afresh on every submit (no cache: nothing tells it about writes), and
  the pure `SearchRanker` ranks them: phrase > all words > some words, then title > card
  text > description/label/file name, then word-start, then recency. Filter chips (type,
  kind, settled, archived, linked to) are the pure `SearchFilter` (`models/`), which
  narrows the documents before ranking; a chip change re-ranks the `SearchReady.documents`
  already read. The route carries ids only: `in=<collection>` (the Collection ⋮ sheet's
  "Search in collection": "In: <title>" chip, only that collection's cards, ✕ widens) and
  `linked=<collection>` ("Find linked cards": lists what links to it at once); the
  controller labels both from `CollectionsRepository.watchAll`. `SearchDestination`
  decides a tap: a hit in the origin collection pops back with the card id (the Collection
  page, which pushed `context.push<String>`, dispatches `CardRevealRequested`); any other
  pushes `CollectionRoute.path(id, focusCardId:)`.
  "Linked to…" (tags via links, §4.1): `SearchFilter.linkedTo` holds
  `SearchLinkTarget`s a document must link out to, all of them (AND), over
  `SearchDocument.linksOut` (one batched `SyncStore.linksOutOf` read). With a
  target and no query, `SearchRanker.browse` lists the matches newest first.
  The chip opens the `LinkPickerSheet` with `SearchFilter.linkPick` (chosen
  targets ✓), and `SearchController.toggleLinkedTo(choice)` applies what it pops.
- The new-collection line (§4.1) is a shared view piece, `lib/ui/new_collection_bar.dart`:
  `showNewCollectionBar` grows the tapped button (the Timeline FAB, or share
  capture's "New collection" row) into a composer-style title line docked
  above the keyboard, over a solid scrim, and pops a `NewCollectionChoice`. Sending
  creates, and back, a tap outside or an empty title shrink it back. The caller passes
  `similarTo`, the pure `SimilarCollectionFinder` (`lib/shared/collections/`) over its own
  `CollectionTitle`s; while it matches, the line offers that one instead ("Open" /
  "Save there").
- `lib/shared/text/` is matching text: `TextFolding.fold` (case, accents, `ё`; one
  unit per unit, so indexes carry over) and `FoldedPhrase.parse` (folded phrase +
  distinct terms). Search, the link picker, connections' mentions and the finder use it.
- `lib/shared/cards/` is what every feature knows of a card: `models/card_kind.dart`
  (`CardKind`, its tag, `forText` / `forFileMime`, `namedByFile`), the Connection-card rule
  `ConnectionCard.targetOf`, the linked-card `CardPreviewText.of`, `TextLinks` (URL runs
  in card text) and the share-sheet boundary `CardSharer` (`SharePlusCardSharer`, logs what
  it catches) over `models/` `ShareableCard` / `ShareableImage`. The feed's own view
  models (`FeedCard`, `LinkTile`, `LinkChip`) stay in `collection`.
- `lib/shared/links/` is a link seen from one end: `models/` (`ConnectedEntityKind`,
  `ConnectionDirection`, the sealed `EndpointPreview`, `ConnectionItem`, `CollectionOpening`,
  `CardLinkOut`)
  and `EndpointPreviews`, the batched endpoint reads over the store. Connections lists them;
  Card Edit lists a card's links out with the same rows.
- `card_reader` (§4.10, migrated; `/cards/:id/read`, `CardReaderRoute`): `CardReaderController`
  (sealed `CardReaderState`) over the concrete `CardReaderRepository` (one card by id, with
  its collection's `CollectionOwnership`) and the shared `UrlOpener`. The `ReaderNote` decides
  `canEdit` / `canSplit` itself. Actions sheet **Read** pushes the path. It is a leaf: Edit and
  Split pop a `CardReaderExit` (in the route file) and the Collection page runs its own flows.
  A long card's feed "Read more" (`CollapsibleCardText`, `CardBubble.onReadMore`) opens it too.
- `lib/shared/url_opener/` is the one browser boundary: `UrlOpener.open(url)` →
  `Result<void, UrlOpenFailure>`, realized by `UrlLauncherUrlOpener` (`package:url_launcher`).
  Collection's `LinkLauncher` is a `result_dart` adapter over it; Present and Media take
  the `UrlOpener` itself.
- `collection_share` (lightweight; design `docs/collection_share.md`, spec
  §10.8) sends one collection as a `.knitc` file. Export: Collection ⋮ →
  "Share as file" → `CollectionShareExportSheet` (size, Include media) →
  send or save. The sheet's Knit / Markdown picker can also write a one-way
  readable copy (`.md`, or `.zip` with a `<title>-media/` folder): the pure
  `CollectionMarkdown` renders the cards (split by `---`, settled `~~`,
  emphasized `**`, translated words) over the reads of
  `CollectionMarkdownExportRepository`. Import: Settings → Data →
  "Import collection", an opened `.knitc` (Android VIEW filter) or a shared
  one (the share-capture gate
  routes it) → `CollectionShareImportController` → the pure
  `CollectionShareImportPolicy` validates the whole file (signatures,
  owner, scope, the foreign-overwrite rule) → preview sheet → every op via
  `applyRemote` → open it. A collection whose `created_by` is someone else's
  is **read-only** everywhere: no composer / reorder / selection / header
  edit (the Collection updater drops writes), a read-only card sheet
  (Connections, Copy, "Link from my card…" = the `LinkFromMine` pick),
  a "from nickname#fp" Timeline line, a local-only archive flag
  (`LocalArchiveRepository`), excluded from move / share-capture targets,
  no widget quick input. Its ⋮ sheet offers Save a copy
  (`ForkPlanner` → `forkCollection`) and Remove (`purgeCollection` + blob GC)
  through the app-wide `ImportedCollectionController`.
  Sharing an index: the pure `ShareReach` (`lib/sync/storage/share/`) counts
  the live outside links for the sheet's warning, and **Include linked
  collections** (`shareSet(id, includeLinked: true)`) bundles each reached
  *own* collection whole, one level deep (a card target brings its
  collection). The manifest lists them in `included` (version 2; a
  single-collection file stays version 1); the policy validates each one
  against its own owner and scope, and the import opens the primary.
- `share_capture` (§4.7, migrated, **Android only**) takes text, photos and
  files shared from other apps (`receive_sharing_intent`; `ACTION_SEND` /
  `SEND_MULTIPLE` filters, activity `singleTask`). The pending share is the
  long-lived `IncomingShares` (`lib/shared/incoming_share/`, in `Dependencies`:
  `start` / `watch` / `take`) over the `IncomingShareSource` boundary
  (`ReceiveSharingIntentShareSource`, `NoIncomingShareSource` off Android).
  The feature is flat: `ShareCapturePage` over `ShareCaptureController`
  (sealed `ShareCaptureState`; `saveTo` / `saveToNew` return a sealed
  `SaveOutcome`) and the concrete `ShareCaptureRepository`. The pure
  `ShareCapturePlanner` makes one card per item, appended after the tail: a
  bare http(s) URL becomes a link card, other text a text card, and a file an
  image, audio or file card by its mime. Each card is its own write, so a
  failed save keeps the cards before it.
- Requests from outside the app are routed in `lib/app/incoming/`
  (composition, like `router.dart`, since they reach several features).
  `router.dart` wraps the Timeline route in `TimelineRequestsGate` and the
  Onboard route in `OnboardRequestsGate`. The Timeline gate shows one request
  at a time: a share goes where the pure `IncomingSharePlan` says (a `.knitc`
  file → the collection_share import, else `ShareCapturePage`), and the
  Timeline is refreshed whenever the capture page closes; a widget tap goes
  where `CollectionWidgets.resolve` says. The Onboard gate takes each request
  and refuses it ("Set up Knit first" for a share or a widget being set up).
  Both pickers (capture, widget) render the shared `lib/ui/collection_picker.dart`
  over `CollectionTitle`s, filtered by `CollectionTitle.matches`.
- `lib/shared/audio_playback/` is the app's one audio player, a long-lived
  process (in `Dependencies`): `AudioPlayback.watch()` streams the sealed
  `PlaybackState` (`PlaybackIdle | PlaybackActive`), and `toggle(source)` /
  `seek` return `Result<void, PlaybackFailure>` (`missing | unplayable`);
  `stop(source)` / `close()` stop. A `PlaybackSource` is an `AttachmentClip`
  (by attachment id) or an `UnsavedClip` (a staged recording, the same bytes
  object); `state.phaseOf(source)` is that clip's phase, or null. The
  boundary is `AudioPlayerPort` (`AudioPlayersAudioPlayer`, which catches
  and logs). The Collection page reads it through the temporary
  `AudioPlaybackMirror` (`Dependencies.playbackState`); the Media and Present
  pages watch it directly (a `StreamBuilder` for Media's mini player, and
  `lib/ui/clip_phase_builder.dart`'s `ClipPhaseBuilder` per audio row or chip,
  which rebuilds only on its clip's phase). `lib/ui/` holds the shared view
  pieces: `AudioMiniPlayer`, `PlaybackFailureText`, `AudioCardChip` (takes a
  plain `PlaybackPhase?`) / `FileCardChip` (feed and slides), `CardSelectableText` (links in card text via `shared/cards`' `TextLinks`; the
  feed passes a `CardTextSelection` so a tap first clears a showing selection,
  `TextSelectionTap`; the card reader passes none) and `ImageGalleryPage`.
- `lib/shared/collections/` is the first shared module: `CollectionsRepository`
  (in `Dependencies`) caches every live collection's header (title,
  description, cover) read from the store itself, streams it
  (`watchAll`/`watch(id)`: cached first, then each change) and owns every
  header write (`saveDetails`/`setCover`/`removeCover`; a cover change deletes
  the replaced attachment). Collections are still created, imported and
  deleted elsewhere, so the Timeline shell calls `refresh()` on each load and
  the Collection shell `refreshCollection(id)`. The unmigrated Timeline and
  Collection pages read headers through `CollectionHeadersMirror` (a
  `Listenable` over `watchAll`, delete once both migrate). `collection_edit`
  (`/collections/:id/edit`, opened from the Collection page) is two
  controllers over it: `CollectionEditController` (details, guarded save and
  cover pick/remove, returned outcomes) and `MediaSummaryController` (the
  Media row, over `lib/shared/media/`).
- `lib/shared/media/` is a collection's media: the concrete
  `CollectionMediaRepository.read(id)` → `CollectionMedia` (photo, audio, file
  and link cards newest first, `MediaItem.fromCard` decides what is media;
  counts, photos). `collection_media` (`/collections/:id/media`, migrated,
  flat) is the overview over it: `CollectionMediaController` (sealed state;
  `CollectionMediaReady` groups each kind by `MediaMonth`), `shareFile` /
  `openLink` returning a `MediaOpenOutcome`, one open at a time; a failure is
  a snackbar. A long-press opens the card at `CardEditRoute.path`.
- Decoded attachment images go through one shared `AttachmentImageCache`
  (`lib/core/attachments/presentation/`): shells `show(owner, ids)` /
  `release(owner)`, pages read `AttachmentImageCacheState` via their scope.
  Shown images are held; released ones stay idle up to a byte budget (LRU).
  Seed just-stored picks with `put` instead of re-reading them.
- `lib/shared/backup/` + the `settings` Data page (§4.5/§5) — identity and data
  go together. A bundle (`BackupArchiveCodec`, format v2) is the signed log, the
  blobs, and `identity.json`: the keypair sealed under the user's passphrase by
  the `IdentityKeyCipher` boundary (`Argon2IdentityKeyCipher`: Argon2id on an
  isolate, then XChaCha20-Poly1305). Two concrete repositories return core
  `Result`s with the `BackupFailure` enum (`corrupt | wrongPassphrase |
  missingIdentity | storage`) and log the cause where they catch it.
  `BackupExportRepository.exportAll` writes the zip; `BackupImportRepository.stage`
  reads a picked file into a `StagedBackup`, a handle that owns its staging dir
  and knows the device's author, so `StagedBackup.kind` asks the pure
  `RestorePolicy`: this identity's own bundle → `merge`, another identity's →
  `replaceDevice` (erase, `SyncStore.adoptIdentity`, replay), and a v1 bundle on
  a fresh device → `missingIdentity`. `merge(staged)` / `replaceDevice(staged, …)`
  / `discard(staged)` take the handle (a wrong passphrase keeps it for a retry).
  Settings "Reset identity" (the user types their nickname to confirm) and
  replace both go through `DeviceEraser` (`lib/app/`, injected), which runs
  `SyncStore.resetDevice` and deletes the blobs.
  Onboarding offers "Restore from backup" on its welcome step
  (`Dependencies.backupImport` / `backupSource`, the one import repository
  Settings uses too).
- `lib/shared/identity/` is this device's identity: `Profile` (nickname, public
  key, fingerprint, `handle`), the `Nickname` value type (trimmed, not blank,
  at most `Nickname.maxLength` = 40 characters as graphemes) and the concrete
  `ProfileRepository` (`load` / `create` = provision the keypair + sign the
  `profile` record / `rename`). `onboard` (flat: `OnboardController` over a
  sealed per-step `OnboardState`, errors as `OnboardMessage` in the step's
  state) creates it or restores it from a backup; `profile` renames it.
- Archived collections (§3.4): a nullable, synced `collection.archived_at` (v6
  migration), written by `SyncStore.setCollectionArchived` on the content
  clock. `homeTimeline()` keeps archived collections, flagged by
  `CollectionSummary.archived`, so the move, share-capture and widget pickers
  still offer them. The Timeline's `TimelineSections` sets them aside, and
  archiving unpins. Home's `PullRevealList` hides the `TimelineArchiveRow` until
  a pull, and the row opens `TimelineArchivePage`, a view over the Timeline's
  own state. Archive and Unarchive live in the shared long-press sheet
  (`widgets/timeline_collection_actions.dart`).
- Home manual order (§4.1): a device-local `timeline.collectionOrder` id list,
  like pins (not synced). The pure `TimelineOrder` is applied per section by
  `TimelineSections.split(order:)`; collections not in it come first, in recency
  order. Long-press sheet **Reorder** (Home only) → `ReorderStarted`, then a flat
  `ReorderableListView` of `TimelineReorderRow`s. `CollectionMoved` is clamped to
  the source section (`TimelineSections.moved`) and saved per drop
  (`SaveOrderEffect`; failure → `TimelineMessage.orderFailed`). App bar: Reset to
  recent (`OrderResetRequested`) and Done.
- Card links (§4.4) live in `lib/shared/links/` and `lib/ui/link_picker/`. The
  concrete `LinksRepository` (`Dependencies.links`; scopes keep the `cardLinks`
  name) owns every link write (`link` / `relink` / `linkAll` /
  `linkToNewCollection` / `unlink`, one transaction each), the picker's reads
  (`collections` / `cardsIn` / `allCards` / `linkedFrom`) and the link
  "Recent" collections (recorded after a collection link). It returns core
  `Result`s with `LinksFailure.storage` and logs where it catches; tests run
  it over `SyncStore.inMemory()` (`test/support/links.dart`), and over an
  unbound `AppGraph()` for a failing one. The picker is
  `lib/ui/link_picker/`: `LinkPickerSheet.show(links:, source:)` builds a
  per-session `LinkPickerController` (immutable `LinkPickerState`; levels read
  once, nothing carries over to the next session) and disposes it on close;
  the "+" Connection mode embeds `LinkPickerView` over a controller the
  Collection page owns. Its search reads every card once per session
  (`allCards`) and matches through the pure `LinkTargetSearch` (every typed
  word starts a label word, folded by `shared/text`). The `LinkPick` rules
  (`LinkSource`: no self-link, no link to the card's own collection;
  `NewConnection`, `LinkSelection`, `LinkFromMine`, `LinkFilterPick`) live in
  `shared/links/models/link_pick.dart`. The picker marks the source card's
  linked targets ✓ (`LinkedTargets`, read when `LinkPick.linkedFrom` is set —
  `LinkSource` only) and pops a `LinkPickerChoice`: `LinkTargetPicked`, or
  `LinkTargetUnpicked(linkId)` for a ✓ target tapped again (Collection:
  `UnlinkRequested`; Card Edit: `RemoveLinkRequested`).
  Where `LinkPick.offersNewCollection` (all but `LinkFromMine`), the
  collections level has a "New collection" row: `LinkPickerSheet.show` grows
  it into `showNewCollectionBar` ("Link there" for a similar title) and pops
  `LinkToNewCollection(title)`. Made in one transaction with its links:
  `LinksRepository.linkToNewCollection` →
  `SyncStore.createLinks(newCollection:)` (a card's link, Card Edit,
  multi-select), or `addConnectionCardToNewCollection` →
  `createLinkedCard(newTargetContent:)` (the "+" Connection block).
- `lib/core/recents/` — the pickers' "Recent" rows (§4.2/§4.4): the pure
  `RecentTargets` MRU (5 kept, 3 shown, `among` drops what the picker wouldn't
  offer) per `RecentPurpose` (move / link), behind narrow
  `RecentTargets{Read,Write}Repository` ports (shared_preferences + in-memory),
  device-local like pins, and the shared `RecentTargetsRow` chips. The
  Collection shell records a target after a successful move and
  `LinksRepository` after a successful collection link.

- `collection_present` (§4.9, migrated, flat) presents a collection as slides at
  `/collections/:id/present` (`PresentRoute`; query `card` = the card to open at,
  `below` = the collections presented under it, bottom first). The Collection
  ⋮ sheet (`CollectionMenuSheet`: Present, Reorder) pushes the path. The page
  builds a `PresentController` (sealed `PresentLoading | PresentFailed |
  PresentReady(deck, index, resumeIndex, overlayVisible)`) over the concrete
  `PresentRepository` (the whole feed with each card's live links;
  `PresentLoadFailure { missing, storage }`). The pure `SlidePlanner` makes the
  `SlideDeck` (`models/`): a title slide, then an image run or an emphasized
  heading opens each slide, settled cards left out; `CardSlide.photos` lists
  each image (`SlideImage`), `SlideDeck.imagesNear` the images kept decoded.
  The resume slide is device-local behind the `PresentProgressStore` boundary
  (`shared_preferences`, keyed by the slide's first card id). `SlideScroll` turns
  the vertical `PageView` when long notes overscroll. A Connection card is a
  `LinkSlide` (`PresentCard.connection`, the feed's `ConnectionCard.targetOf`
  rule). Links are followed through the pure `PresentFollow`: jump in this deck
  (`SlideDeck.slideOfCard`, settled → nearest earlier card), go back to a
  collection further down, or present on top (`PresentOnTop` carries the stack,
  and the page pushes its path). Going back pops with a `ReturnToPresentation`
  that each page takes or passes on. A deep-linked open doesn't save the resume
  slide until the viewer turns. The app-scope `PresentScreenHold` (in
  `Dependencies`) refcounts the stacked pages over the `PresentScreenPort`
  boundary (`PlatformPresentScreen`: wakelock on + system bars hidden, then
  back once the last closes). Closing a presentation stops only the clip it
  played; a refused link is `PresentMessage.linkOpenFailed`.

- `collection_widget` (migrated, **Android only**) is the home-screen widget
  that opens Knit on one collection. Native side (`android/.../knit/`):
  `CollectionWidgetProvider` draws a title tile from SharedPreferences
  (`CollectionWidgetStore`). `CollectionWidgetConfigureActivity` accepts a
  newly placed widget right away and hands the pick to MainActivity. The
  `knit/collection_widget` method channel (`CollectionWidgetChannel`) carries
  requests in and bindings and tiles out. Dart side: the long-lived
  `CollectionWidgets` (`lib/shared/collection_widgets/`, in `Dependencies`)
  over the `CollectionWidgetHost` boundary
  (`MethodChannelCollectionWidgetHost`, `NoCollectionWidgetHost` off
  Android) holds the pending request (`start` / `watch` / `take`).
  `resolve(request)` turns it into a sealed `CollectionWidgetTap`
  (`OpenBoundCollection` / `BoundCollectionRemoved`, which redraws the tiles /
  `ChooseWidgetCollection`), which `TimelineRequestsGate` shows: the
  collection, or the feature's `CollectionWidgetPickerPage` (its controller's
  `choose` returns a `BindOutcome`). `keepTilesCurrent()` returns a
  `TileKeeping` handle (the Timeline gate holds it, refreshes it on hide and
  stops it on dispose): tiles are redrawn through the pure
  `CollectionWidgetTilePlanner` on every `CollectionsRepository.watchAll`
  event, coalesced, and an unchanged plan isn't re-sent. A deleted
  collection's widget shows "removed" and taps through to the picker.
  A live tile also has a ✎ quick-input button (`QuickInputRequest`): the gate
  opens the collection with `CollectionRouteArgs.quickInput`, so the composer
  autofocuses, a bare URL is sent as a link card (`CardKind.forText`), and the
  first saved card pops the page (`true`) and returns to the home screen.
  Every widget tap first clears the stack back to the Timeline.

### `packages/` — extracted local packages (path deps)
- `sql_migrator/` — backend-agnostic sqflite schema migrator (used by the prod
  graph). `effect_emitter/` — the `EffectEmitter` UI side-effect seam
  (cross_feature.md §4).

### `design/icon/` — the app icon (source of truth)
- The knotted k ("Two strands": white stem, peach strand on `#5B6CFF`). `knot.js` is
  the one geometry, with real gaps cut at the crossings, so layers can be transparent.
  The HTML galleries are the design previews (`knot_k.html` is the chosen one).
  `node design/icon/build_icons.mjs` (needs `resvg` + `magick`) regenerates every
  platform icon: the Android adaptive vector foreground + monochrome layers, the legacy
  mipmaps, iOS/macOS asset catalogs, web, and the Windows `.ico`. Never edit those
  outputs by hand.

## Key invariants (don't break)

- **One transaction per apply:** projection write + `change_log` insert +
  `device_clock` save commit together (§8.5). `SyncStore` does this via
  `UnitOfWork`; never split them.
- **Reorder freezes `hlc_*`, bumps `position_*`** (§8.4); content and placement
  are merged on separate clocks and blended by overlay (§7.6).
- **`created_by` is immutable**, copied forward on every edit, and is **not** a
  merge comparator input (§6.2/§6.9).
- **Verify over received `payload` bytes**, never re-canonicalize (§7.0/§8.5);
  the projection is a cache — verify via `change_log`, not the blended row.
- **Rebuild-from-log is the correctness gate** (§8.9): replay in `seq` order
  through the merge-core → identical projection regardless of arrival order.

<!-- agent-kit:gates begin. Written by agent-kit-repo-setup --full-gate ci from agent-kit/conventions/gates-ci.md; edit it there, not here. `--full-gate local` removes it. -->
## Gates: the full gate runs on GitHub Actions

This repo's full gate (the whole test suite, every lint, release builds) is
too heavy for the machine agents work on. It runs on GitHub Actions instead.

- **Per step, per commit:** at most a compile or analyze of what changed
  (`agent-gated cargo check -p <crate>`, `flutter analyze <files>`, or this
  repo's own narrow command). Tests and lints run in the full gate. Never
  the whole suite locally.
- **Full gate** (once, before landing; again after a rebase):
  commit, then run `agent-ci`, bare: not piped, since `| tail` hides its
  exit code. It pushes the current work branch to GitHub, waits for every
  workflow run on that commit, and prints one line per run, with a red
  run's log tail and path. It takes as long as CI does, so run it in the
  background (`timeout: 1800000`) and wait for it to exit.
- **Nothing is known until `agent-ci` exits.** It may still be pushing, or
  about to refuse; don't tell anyone CI is running. Its last line is the
  verdict, and the exit code matches:
  `CI PASSED` (0), `CI FAILED` (1: read the logs), `CI NOT RUN: <why>`
  (2: nothing ran on GitHub; fix the why), `CI STILL RUNNING` (3: it
  stopped waiting; run `agent-ci` again and it waits on the same runs
  without pushing). Code that already passed is `CI PASSED ... (cached)`.
- `agent-ci` is the one push allowed without asking: a work branch, to the
  CI remote. It refuses the main branch. Never push the main branch yourself.
- Red CI is a failed gate like any other: read the log it names, fix it in a
  new commit, and run `agent-ci` again.
<!-- agent-kit:gates end -->
