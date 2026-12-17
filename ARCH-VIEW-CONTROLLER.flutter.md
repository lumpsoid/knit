# Architecture: view → controller → shared modules — Flutter / Dart binding

Binds @ARCH-VIEW-CONTROLLER.md to Flutter. It adds no new rules: every choice
here is one answer to a question that file leaves to the stack. If a choice
here conflicts with that file or with @CODE-PRINCIPLES.md, they win.

Default to the SDK. A package earns its place the way an abstraction does: it
does something the SDK can't, and a test or a real requirement forces it.

---

## Layout

```
lib/
  main.dart                    composition root: builds Dependencies, runs App
  app/
    dependencies.dart          every app-scope shared module, built once
    app.dart                   MaterialApp.router, theme, localization
    router.dart                the only place that maps a path to a page
  core/                        primitives with no feature knowledge
    result.dart                Result / Ok / Err
    idempotency_key.dart
  shared/                      shared modules: concepts in their own words
    friends/
      models/friend.dart       one file per model
      models/friend_id.dart
      friends_api.dart         boundary: abstract interface class
      http_friends_api.dart    its real implementation
      friends_failure.dart     what the boundary can report (or one per method)
      friends_repository.dart  concrete: cache, dedup, invalidation
      friendship_rules.dart    pure rules true in every feature
    generation/
      ...
  ui/                          shared view pieces: plain values in, callbacks out
    friend_avatar.dart
  features/
    feed/
      feed_page.dart           view: creates, wires, and disposes controllers
      feed_controller.dart
      feed_state.dart          sealed state
      feed_outcomes.dart       sealed outcome per operation
      feed_message.dart        enum: what the user should be told
      feed_message_text.dart   view-side: FeedMessage → localized String
      top_friends.dart         a rule only this feature uses
      widgets/                 widgets private to this feature
l10n/                          ARB files (gen-l10n)
test/                          mirrors lib/
  fakes/                       hand-written fakes, one per boundary
```

- A feature never imports another feature. Shared code moves to `shared/`
  (a concept) or `ui/` (a view piece); a navigation target is a route path.
- `core/` holds only what has no domain meaning. `Friend` is never in
  `core/`.

---

## Types

- **State and outcomes:** `sealed class` with `final class` cases, matched with
  `switch` expressions. No code generation: Dart 3 sealed classes, records, and
  patterns cover it.
- **Ids:** extension types — `extension type const FriendId(String value) {}`.
  Zero cost, and an id can't be passed where another id is expected.
- **Value types with a rule:** `final class` with a private constructor and a
  `static Result<Email, EmailError> parse(String raw)`. Nothing downstream
  re-validates.
- **Result:** one generic type in `core/`, for every operation with two outcomes.

  ```dart
  sealed class Result<T, F> { const Result(); }
  final class Ok<T, F> extends Result<T, F> { const Ok(this.value); final T value; }
  final class Err<T, F> extends Result<T, F> { const Err(this.failure); final F failure; }
  ```

  - **Two outcomes, success or failure** → the generic `Result<T, F>`.
  - **The failure type** → one per boundary by default
    (`enum FriendsFailure { offline, notFound, server }`); one per method
    (`CreatePostFailure`) once the methods fail differently. It never names a
    feature.
  - **More than two meaningful outcomes, or an outcome that isn't an error**
    → a dedicated sealed type named after the operation
    (`StartGenerationResult`: `Started | AlreadyRunning | QuotaExceeded |
    Failed`).
- **Equality:** none by default. Tests match with `isA<T>().having(...)` or
  patterns. Override `==` only on value types that are compared in logic.
- No `!`, `as`, or `late` to quiet the analyzer. `late final` is allowed only
  for a field assigned in `initState`.

---

## Controller

A `ChangeNotifier` with exactly one public state field.

```dart
final class FeedController extends ChangeNotifier {
  FeedController({required GenerationTracker generations, required PostsRepository posts})
      : _generations = generations, _posts = posts;

  final GenerationTracker _generations;
  final PostsRepository _posts;
  StreamSubscription<List<Generation>>? _running;
  bool _disposed = false;

  FeedState _state = const FeedLoading();
  FeedState get state => _state;

  void _emit(FeedState next) {
    if (_disposed) return;            // an operation may finish after the page closed
    _state = next;
    notifyListeners();
  }

  /// Loads the first page and starts following running generations. Never throws.
  Future<void> load() async { ... }

  /// Starts generating a post with [friend]. On [GenerateStarted], a pending
  /// item is already at the top of [state]. Never throws.
  Future<GenerateOutcome> generateWith(FriendId friend) async {
    final loaded = _state;
    if (loaded is! FeedLoaded) return const GenerateFailed(FeedMessage.notReady);
    if (loaded.isGeneratingWith(friend)) return const AlreadyGenerating();
    _emit(loaded.withStarting(friend));                 // marked before the first await

    final result = await _generations.start(friend, IdempotencyKey.random());
    switch (result) {
      case Ok():  return const GenerateStarted();       // the tracker's stream adds the item
      case Err():
        _emit(loaded.withoutStarting(friend));
        return const GenerateFailed(FeedMessage.generationFailed);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _running?.cancel();
    super.dispose();
  }
}
```

- Constructor injection only, with named `required` parameters. The controller
  never looks anything up and never sees a `BuildContext`.
- One `state` field of a sealed type. No second notifier, no public stream, no
  public setters.
- Every subscription it opens, it cancels in `dispose`.

---

## View

The page is a `StatefulWidget` that creates its controllers, wires them, and
disposes them.

```dart
final class FeedPage extends StatefulWidget {
  const FeedPage({super.key, required this.generations, required this.posts, required this.friends});
  final GenerationTracker generations;
  final PostsRepository posts;
  final FriendsRepository friends;

  @override
  State<FeedPage> createState() => _FeedPageState();
}

final class _FeedPageState extends State<FeedPage> {
  late final FriendsStripController _strip;
  late final FeedController _feed;

  @override
  void initState() {
    super.initState();
    _strip = FriendsStripController(friends: widget.friends)..load();
    _feed = FeedController(generations: widget.generations, posts: widget.posts)..load();
  }

  @override
  void dispose() {
    _strip.dispose();
    _feed.dispose();
    super.dispose();
  }

  Future<void> _generateWith(FriendId friend) async {
    final outcome = await _feed.generateWith(friend);
    if (!mounted) return;
    switch (outcome) {
      case GenerateStarted() || AlreadyGenerating():
        break;
      case GenerateFailed(:final message):
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message.text(context))));
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        ListenableBuilder(
          listenable: _strip,
          builder: (context, _) => FriendsStrip(state: _strip.state, onTap: _generateWith),
        ),
        Expanded(
          child: ListenableBuilder(
            listenable: _feed,
            builder: (context, _) => FeedList(state: _feed.state),
          ),
        ),
      ]);
}
```

- **The page receives shared modules through its constructor**, from the
  router. No service locator and no `InheritedWidget` lookup for dependencies,
  so `initState` never needs a `context`.
- **One `ListenableBuilder` per controller**, wrapped as tightly as possible
  around the part that reads it.
- **`if (!mounted) return;` after every `await`** in the view, before touching
  `context`.
- **No `context` in `initState`.** Anything that must show on load is state,
  rendered in `build`.
- Widgets below the page take state values and callbacks, never a controller.

### Messages

```dart
// feed_message_text.dart
extension FeedMessageText on FeedMessage {
  String text(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (this) {
      FeedMessage.notReady => l10n.feedNotReady,
      FeedMessage.generationFailed => l10n.feedGenerationFailed,
    };
  }
}
```

An exhaustive `switch`: a new message without a translation doesn't compile.
Localization is `flutter_localizations` with `gen-l10n` and ARB files.

---

## Composition root and navigation

```dart
// app/dependencies.dart
final class Dependencies {
  Dependencies({required this.friends, required this.generations, required this.posts});

  factory Dependencies.production() {
    final client = http.Client();
    return Dependencies(
      friends: FriendsRepository(HttpFriendsApi(client)),
      generations: GenerationTracker(HttpGenerationApi(client)),
      posts: PostsRepository(HttpPostsApi(client)),
    );
  }

  final FriendsRepository friends;
  final GenerationTracker generations;
  final PostsRepository posts;
}
```

- `main()` builds `Dependencies.production()` once and passes it to `App`.
  Tests build `Dependencies(...)` with fakes behind the real repositories.
- **Navigation is `go_router`.** `router.dart` is the only file that maps a
  path to a page and the only one that reads `Dependencies`. Pages navigate
  with a path that carries an id — `context.push(FriendRoute.path(id))` — and
  never construct another feature's page.
- Each route has a small `abstract final class FriendRoute { static String
  path(FriendId id) => '/friend/${id.value}'; }` next to its page, so paths
  aren't string literals at call sites.

---

## Shared modules

- **Boundary:** `abstract interface class FriendsApi`. Its implementation
  catches every exception and returns `Err(FriendsFailure.x)`. Nothing above
  the boundary uses `try`/`catch`.
- **Repository:** concrete, one instance in `Dependencies`. Exposes
  `Stream<T> watch…()` that emits the cached value first, then fresh values.
  Deduplicates in-flight reads with a stored `Future`. Mutations update the
  cache, so every watcher updates.
- **Long-lived process** (`GenerationTracker`): concrete, one instance, owns
  the running items, exposes `watchRunning()` and `start(...)`.
- Streams are broadcast, and each controller cancels its own subscription.

---

## Tests

- **Pure rules and value types:** plain unit tests, no fakes.
- **Controllers:** the real repository over a fake boundary. Call an
  operation, then assert on the returned outcome and on `controller.state`.
  This is the main test layer.

  ```dart
  test('a second tap while starting is refused', () async {
    final api = FakeGenerationApi();
    final feed = FeedController(generations: GenerationTracker(api), posts: PostsRepository(FakePostsApi()));
    await feed.load();

    final first = feed.generateWith(anna);
    final second = await feed.generateWith(anna);

    expect(second, isA<AlreadyGenerating>());
    await first;
    expect(api.startCalls, 1);
  });
  ```

- **Fakes:** hand-written, one per boundary, in `test/fakes/`, implementing
  the abstract interface with in-memory data and call counters. No mocking
  package.
- **Widget tests:** only for wiring a rule can't cover — an outcome shown as a
  snackbar, a tap reaching the right operation. Never to check a rule.

---

## Gate

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Lints: `flutter_lints`, plus `prefer_final_locals`, `unawaited_futures`, and
`always_declare_return_types` in `analysis_options.yaml`.

---

## What the project still names

- Its **reference feature**: one feature written to this file end to end.
  Read it before writing a new one.
- Packages beyond this file, each with the reason it earned its place.
