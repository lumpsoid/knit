# Architecture: view → controller → shared modules

For UI apps built on this architecture. It binds @CODE-PRINCIPLES.md to
concrete roles; where the two seem to disagree, the principles win and this
file is wrong. Language- and framework-agnostic: the project file binds it to
a stack (see the last section).

---

## The roles

Each role hides one kind of knowledge. Add nothing between them without a
stated reason — no use-case layer, no per-screen service, no pass-through.

| Role | Knows | Never knows |
|---|---|---|
| **View** | layout, the UI framework, localization, navigation, *when* it is safe to show something | business rules, where data comes from |
| **Controller** | one screen area's state and the story of each user intent | the UI framework, the locale, other controllers |
| **Rules** (value types, entity methods, policies) | one decision each, pure | I/O, the UI |
| **Shared module** | one concept in its own words, its data and freshness | which features use it |
| **Boundary** | the outside world: network, disk, clock, platform | what anyone does with the result |

---

## Rules

### V1. The view selects, never decides

**The view chooses which fields to show and how to lay them out; it never
filters, orders, limits, or ranks by a business rule.**

- *Think:* a rule in the view is invisible to anyone reading the logic, costs
  a UI test to check, and gets copied when a second screen needs it.
- *Apply:* "as many as fit" is the view's call. "The ten most active" is a rule
  — it belongs in the controller or a policy, and the view renders the result.

### V2. One controller per independent area of a screen

**A controller holds one screen area's state and tells that area's story.**

- *Think:* a controller lives as long as its screen and has its screen's
  shape. Sharing an instance across screens shares lifetimes and state.
- *Apply:*
  - Areas that can be understood alone get their own controller. Areas whose
    data is entangled (one list showing both, one replacing the other) share
    one.
  - Controllers never call each other. The view wires them, passing ids.
  - Reuse a controller *class* across screens only while behavior is
    identical; separate instances always. The first behavioral difference
    splits the class — never a flag. A difference in which fields are shown
    is the view's (V1) and splits nothing.
  - What screens really share is data and its freshness. That lives in a
    shared module (V5), not in a shared controller.

### V3. Every controller operation has the same shape

**Guard, fetch, decide, act, return — named after the user's intent.**

- *Think:* once a reader knows the shape, every new operation costs almost
  nothing to read. Consistency is a reading tool.
- *Apply:* operations never throw to the view. Boundaries turn exceptions into
  result values; the controller turns results into outcomes. Each public
  operation carries a one-line comment stating its guarantee, so a reader can
  trust it without opening it.

### V4. Effects are returned, not pushed

**The controller says what happened; the view decides when to show it.**

- *Think:* a controller that calls into the view (callbacks, listeners
  attached after construction) creates a hidden timing rule — "only call once
  the view is ready" — that nothing enforces.
- *Apply:*
  - Effect of a user action (show a message, navigate) → the operation
    returns an outcome value, and the view handles it where it made the call.
  - Anything the user did not just trigger (initial load, refresh, background
    change) → it is state, and the view renders it.
  - User-facing text crosses as a feature-scoped message identifier; the view
    turns it into localized text.
  - "Already in progress" is controller state, checked and marked before the
    first suspension point (principle 8). A disabled button renders it.

### V5. Share concepts, not jobs

**A shared module is a concept several features use, in its own words. It is
never a controller, never screen state.**

- *Think:* the test is: delete every feature but one — does the module still
  make sense in its own words? If it only makes sense as "what the feed and
  the profile both call", it is feature code in the wrong place.
- *Apply:* extract it when a second feature needs the thing, not before. It
  never imports a feature's types or messages. There are three kinds:

  1. **A domain concept** — model, value types, rules true in every feature,
     a boundary for its source, and a concrete repository that owns cache,
     request dedup, and invalidation. Every screen watching it stays
     consistent without controllers notifying each other.
  2. **A long-lived process** — something with a lifetime longer than any
     screen (an upload, a generation, a sync). It owns the running instances
     and exposes start and watch; controllers merge its state into theirs.
  3. **A shared view piece** — takes plain values and callbacks; no
     controller, no fetching, no decisions. The only way UI is shared.

  A rule only one feature uses stays in that feature, even if it is about the
  shared concept. It moves into the shared module, renamed in the concept's
  own terms, when a second feature needs it.

---

## Example

A feed screen: a friends strip on top, posts below. Tapping a friend starts
generating a post with them; while it runs, a pending item sits at the top of
the feed. Separate screens list all friends and show one friend.

```
friends/                       shared: domain concept
  friend, friend_id            models, value types
  friends_api                  boundary (network)
  friends_repository           concrete: cache, dedup, invalidation
    watchAll(), watch(id), unfriend(id)
generation/                    shared: long-lived process
  generation_api               boundary
  generation_tracker           watchRunning(), start(friend, key)
ui/friend_avatar               shared: view piece

feed/
  friends_strip_controller     watchAll → top 10 by interaction (feed rule) → state
  feed_controller              posts + running generations, one list, one sum type
    generateWith(friend) → Started | AlreadyGenerating | Failed(message)
  feed_view                    wires strip tap → feed.generateWith(id); shows Failed
friends/list/
  friends_list_controller      watchAll → search, pagination → state
friend/
  friend_controller(id)        watch(id), unfriend → state
```

- The strip and the feed are separate controllers: the strip can be
  understood alone. Posts and pending generations share one: they are one
  list, and a finished generation replaces its pending item.
- The view is the only place the two areas meet, and only an id crosses.
- Success needs no view code: the pending item is already in the feed's state.
  Only the failure outcome is handled where the tap happened.
- Opening a friend passes `FriendId`; the repository's cache makes it instant.

---

## What a stack binding must decide

This file leaves these to the stack. A stack file next to this one
(`ARCH-VIEW-CONTROLLER.<stack>.md`, e.g. `.flutter.md`) answers each of them;
without one, the project's own instructions must. Either way the project
names a **reference feature** that shows all of them end to end — read it
before writing a new feature.

- How a controller exposes state and notifies the view, and how it is
  disposed.
- The composition root: who constructs shared modules (app scope) and
  controllers (screen scope), and how they receive their dependencies.
- The result type boundaries return, and how outcomes and state sum types
  are declared.
- How a message identifier becomes localized text.
- Directory and file naming for features, shared modules, and view pieces.
- Where test fakes for boundaries live, and how a controller test is set up.
