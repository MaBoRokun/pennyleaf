# From Android to Flutter

For a developer who knows Kotlin, Compose and coroutines. Each section names the
closest Android idea, shows where this app uses it, and says **where the analogy
breaks**. That last part is the one to read twice.

Contents: [Language](#language) · [Async](#async) · [UI](#ui) ·
[State](#state-and-dependencies) · [Data](#data-and-background-work) ·
[Project](#project-build-and-tests) · [Platform](#platform)

---

## Language

### Null safety

`String?`, `?.` and `??` (Kotlin's `?:`) work as you expect. `!` is `!!`. `late`
is close to `lateinit`, and `late final x = f();` is `by lazy`.

See the `late final` fields in
[account_edit_screen.dart](../lib/features/accounts/account_edit_screen.dart).

**Where it breaks:** Dart promotes local variables after a null check, but not
public or non-final fields, because a subclass could turn them into getters. The
idiom is a pattern: `if (user.name case final name?) { ... }`. It is used all
over this project.

### Sealed classes and `when`

`sealed class` and exhaustive `switch` match Kotlin closely. `switch` is also an
expression.

See [failure.dart](../lib/domain/failure.dart) and the exhaustive switch in
[failure_text.dart](../lib/ui/failure_text.dart). Add a subclass and the compiler
shows every place that has to handle it.

**Where it breaks:** Dart patterns take objects apart:
`Locked(problem: AuthOutcome.lockedOut)` tests type and field at once. Kotlin has
no direct counterpart. Subclasses must be in the same file, not only the same
package. Generics are kept at run time, so `is List<int>` really works.

### Data classes and records

There is no `data class`. Dart offers two things instead:

- **Records** for values without behavior: `({CalendarDate start, CalendarDate end})`
  in [calendar_date.dart](../lib/domain/calendar_date.dart). They compare by value.
- **Classes** with `==`, `hashCode` and `copyWith` written by hand, such as
  `Money` in [money.dart](../lib/domain/money.dart).

**Where it breaks:** a record type has no name of its own. `typedef` only gives
it an alias, so two aliases with the same shape are the same type. And
`copyWith` cannot tell "not given" from `null`. This project passes a function
for nullable fields, `until: () => null`; see `RepeatInput` in
[editor_state.dart](../lib/features/transactions/editor_state.dart).

### Extensions

`extension L10nContext on BuildContext` in [l10n.dart](../lib/l10n/l10n.dart)
adds `context.l10n`, like a Kotlin extension property.

**Where it breaks:** as in Kotlin they are resolved by static type. If two
imported extensions offer the same name, the call does not compile, while Kotlin
lets you rename the import. Dart has no extension with a receiver scope, so there
is no `with(density) { ... }` and no type-safe builder DSL.

### Visibility

`_name` is private **to the file**, not to the class. There is no `internal`.
[architecture_test.dart](../test/architecture_test.dart) does what module
boundaries would do in Gradle.

---

## Async

### `suspend` and `Future`

`async`/`await` reads like a suspend function.
[transactions_repository.dart](../lib/data/repositories/transactions_repository.dart)
is a typical file.

**Where it breaks:**

- A `Future` is hot. Calling the function starts the work, like `async { }` and
  not like a suspend call. Forgetting `await` still runs it. The lint
  `unawaited_futures` is on for that reason, and `unawaited(...)` marks intent.
- There is no structured concurrency. Nothing cancels a `Future`. After an
  `await` the screen may be gone, so widgets check `if (!mounted) return;`. For
  a long import the app passes its own `CancelToken`; see
  [files_repository.dart](../lib/data/repositories/files_repository.dart).

### `Flow` and `Stream`

`Stream` is `Flow`, `StreamController` is `callbackFlow` or `MutableSharedFlow`,
`listen` is `collect`.

`Repository.watch` in
[repository.dart](../lib/data/repositories/repository.dart) turns database
changes into a stream.

**Where it breaks:** a normal stream allows one listener, once. A broadcast
stream allows many but drops events when nobody listens. There is no `StateFlow`
with a current value; Riverpod plays that part here. Operators such as `combine`
are not in the standard library.

### Dispatchers and isolates

This is the biggest difference. Dart code runs on one thread per isolate, and
isolates **share no memory**. There is no `withContext(Dispatchers.IO)`.

- I/O does not need another isolate. The event loop waits for it.
- Heavy computing does. `compute(function, message)` starts an isolate, copies
  the message there and the result back. See
  [background.dart](../lib/data/background.dart), used for CSV, encryption and
  reports.

**Where it breaks:** there are no locks and no data races inside an isolate, but
objects are copied between isolates. This project had a bug from exactly that:
`Currency` compared by identity, and a copied currency was no longer equal. The
fix is `==` in [currency.dart](../lib/domain/currency.dart), and
[money_test.dart](../test/domain/money_test.dart) has the test. The web has no
isolates at all.

---

## UI

### Composables and widgets

A widget is a class whose `build` returns other widgets. `StatelessWidget` is a
composable without `remember`.

See `EmptyState` in [widgets.dart](../lib/ui/widgets.dart).

**Where it breaks:** a composable *emits* UI as a side effect. `build` *returns*
a description, so you can store widgets in variables and lists. That is why
`summary` and `lists` in [home_screen.dart](../lib/features/home/home_screen.dart)
can be arranged in one or two columns.

### `remember` and `State`

`remember { }` becomes a field in the `State` object of a `StatefulWidget`.
`LaunchedEffect` becomes `initState`, `DisposableEffect` becomes `dispose`, and
`rememberUpdatedState` is not needed because `widget.x` is always current.

See `_SplitScreenState` in
[split_screen.dart](../lib/features/transactions/split_screen.dart).

**Where it breaks:** nothing is observed. Changing a field does nothing until
`setState`. And you must dispose controllers yourself.

### Recomposition and rebuilds

`setState` rebuilds the widget and everything it returns.

**Where it breaks:** Compose skips composables whose inputs did not change.
Flutter skips a child only if it is the *identical* object. Two habits follow:
write `const` widgets, and pass an unchanging child through a builder.
`_AccountEvents` in [app.dart](../lib/app/app.dart) watches sync without
rebuilding the app, because its `child` stays the same object. Rebuilds are cheap
anyway: they create descriptions, not views.

### Three trees

| Flutter | Compose | Lives |
|---|---|---|
| Widget | the call and its arguments | one frame |
| Element | slot table entry | as long as type and key match |
| RenderObject | LayoutNode | with its element |

`BuildContext` *is* the element. `Theme.of(context)` walks up from there and
subscribes, like reading a `CompositionLocal`. `AmountPrivacy` in
[widgets.dart](../lib/ui/widgets.dart) is a home-made one.

**Where it breaks:** a context belongs to one place in the tree. Using the
context of a screen to find something *inside* that screen fails, and so does a
context after its widget is gone.

### Keys

`key(id) { }` is `ValueKey(id)`. Lists that reorder need them; see
[accounts_screen.dart](../lib/features/accounts/accounts_screen.dart). A changed
key throws the state away on purpose: `AnimatedAmount` uses the currency as its
key, so euros never count over into dollars.

### Modifiers and wrapper widgets

`Modifier.padding().background().clickable()` becomes nested widgets:
`Padding(child: ColoredBox(child: InkWell(...)))`.

**Where it breaks:** the order is outside in, the same as the modifier order, but
you see it as nesting. There is no `Modifier` parameter to pass along. A caller
wraps the widget instead, so a reusable widget should not add outer margins.

### Constraints and layout

"Constraints go down, sizes go up, parent sets position." Compose works the same
way, and a child is measured once per pass there too.

**Where it breaks:** unbounded constraints are an everyday error in Flutter. A
`ListView` inside a `Column` has infinite height and fails; wrap it in `Expanded`
(`weight(1f)`), as in
[transactions_screen.dart](../lib/features/transactions/transactions_screen.dart).
`Expanded` works only directly inside a `Row` or `Column`. Too large content is
not clipped silently: debug builds draw yellow stripes, and tests fail.

### Drawing

`Canvas` in Compose is `CustomPaint` with a `CustomPainter`; see
[charts.dart](../lib/ui/charts.dart). `shouldRepaint` decides what the snapshot
system decides for you in Compose. Drawings are invisible to screen readers until
you describe them, here with `semanticsBuilder`.

---

## State and dependencies

### ViewModel and Riverpod

A `Notifier` is a `ViewModel` with a `StateFlow`: `state` is the value,
`ref.watch` is `collectAsStateWithLifecycle`, `ref.read` is a one-time access.

See `EditorController` in
[editor_controller.dart](../lib/features/transactions/editor_controller.dart).

**Where it breaks:** a provider is a global *description*; the value lives in the
`ProviderContainer`. Its life is not tied to a screen but to being listened to.
`autoDispose` ends it when nobody listens. There is no `SavedStateHandle`, so see
[process death](#process-death).

### Hilt and providers

`Provider((ref) => Service(ref.watch(other)))` replaces module and `@Inject`. The
compiler checks the types, and there is no generated code.

[providers.dart](../lib/app/providers.dart) declares them and
[main.dart](../lib/main.dart) supplies the platform services through overrides.
Tests do the same with fakes in [test/support/app.dart](../test/support/app.dart).

**Where it breaks:** providers are reactive. If `ledgerProvider` changes because
another database opens, everything that watches it is built again. Hilt objects
stay as they are. A missing binding is found at run time, not at compile time.

### Navigation Compose and go_router

Routes are paths in [router.dart](../lib/app/router.dart), arguments are path and
query parameters. `StatefulShellRoute` keeps a back stack per tab.

**Where it breaks:** `context.go` replaces the stack with what the path
describes, `context.push` adds to it. Mixing them up is the classic mistake. A
result comes back as the return value of `push`. Back handling is `PopScope`,
which must know *in advance* whether leaving is allowed, because predictive back
and the iOS swipe start the animation before you can decide.

---

## Data and background work

### Room and Drift

Tables are classes, `@DriftDatabase` is `@Database`, a generated file ends in
`.g.dart`, and queries can be watched.

See [database.dart](../lib/data/database.dart).

**Where it breaks:** Room checks SQL strings at compile time. Drift checks
queries written in Dart; the raw strings in `customSelect` are only checked by
tests. Drift needs to be told which tables a raw query reads. Migrations are Dart
functions with typed snapshots of the old schemas, and the test helper compares
the result with a new database, like `MigrationTestHelper`.

### WorkManager

There is none here, on purpose. Dart code only runs while the app does, unless a
plugin starts another engine in the background, and iOS gives no promise about
when that happens.

So the app creates missed recurring entries when it *starts*
(`createDue` in
[planning_repository.dart](../lib/data/repositories/planning_repository.dart)),
hands reminders to the system in advance
([reminder_service.dart](../lib/app/reminder_service.dart)), and syncs while it
is open ([sync_controller.dart](../lib/app/sync_controller.dart)).

**Where it breaks:** a notification cannot contain anything that changed since it
was scheduled.

---

## Project, build and tests

### Gradle and pub

`pubspec.yaml` is `build.gradle.kts` and the version catalog in one.
`pubspec.lock` is a real lock file and belongs in Git. `flutter pub get` is sync.
The folders `android/` and `ios/` are real projects around the Dart code.

**Where it breaks:** one version of each package for the whole app, no
configurations like `debugImplementation` apart from `dev_dependencies`, and no
modules inside this project.

### Build types and flavors

Debug, profile and release exist as in Android. Debug runs with a JIT compiler
and assertions, and is much slower: never judge performance there. Instead of
flavors this project has two entry points, [main.dart](../lib/main.dart) and
[main_demo.dart](../lib/main_demo.dart), and values from `--dart-define`; see
[sync_config.dart](../lib/data/sync/sync_config.dart).

**Where it breaks:** hot reload keeps the state and changes the code. That is
closer to magic than Apply Changes, but `main`, `initState` and field
initializers do not run again. Use hot restart for those.

### Resources and ARB

`strings.xml` is [app_en.arb](../lib/l10n/app_en.arb), with typed methods:
`l10n.splitRest(amount)`. Plurals use ICU syntax. Dimensions and colors are Dart
code in [theme.dart](../lib/ui/theme.dart), and dark mode is a second object, not
a `-night` folder.

**Where it breaks:** strings need a `BuildContext`, so there is no
`getString` in a view model. View models return typed values and the widget turns
them into text. In Ukrainian the plural form "one" also covers 21 and 31.

### Compose tests and widget tests

`composeTestRule.onNodeWithText("Save").performClick()` is
`tester.tap(find.text('Save'))`. Widget tests run on your computer without an
emulator, all of them in well under two minutes.

See [editor_test.dart](../test/widget/editor_test.dart).

**Where it breaks:** time is fake. Nothing moves until `pump`, and
`pumpAndSettle` waits for animations but not for timers or real isolates. This is
why the tests replace `compute`. Screenshots are "golden" tests in
[golden_test.dart](../test/golden/golden_test.dart).

---

## Platform

### Process death

`rememberSaveable` and `SavedStateHandle` have no good counterpart. Flutter has
`RestorationMixin`, but it is rarely used. This app stores the unsaved entry in
its database after every change; see `_keepDraft` in
[editor_controller.dart](../lib/features/transactions/editor_controller.dart).

**Where it breaks:** rotation does *not* recreate anything. The activity handles
the change and Flutter lays out again. So process death is easy to forget: test
it with `adb shell am kill io.github.maborokun.pennyleaf`.

### Platform channels

A `MethodChannel` is a small RPC between Dart and Kotlin or Swift.
[device_platform.dart](../lib/data/platform/device_platform.dart) calls
`setHidden`, and
[MainActivity.kt](../android/app/src/main/kotlin/io/github/maborokun/pennyleaf/MainActivity.kt)
answers.

**Where it breaks:** names and types are strings at run time. A typo is a
`MissingPluginException`. For larger interfaces use the `pigeon` generator.

### Flutter, Kotlin Multiplatform, Compose Multiplatform

| | Flutter | KMP | Compose Multiplatform |
|---|---|---|---|
| Shares | everything | logic | logic and UI |
| UI on iOS | own renderer | SwiftUI | own renderer (Skia) |
| Language | Dart | Kotlin | Kotlin |
| Use native APIs | plugins, channels | directly | directly |
| Looks native | imitates | is native | imitates |

- Take **KMP** when you have a Kotlin app and want native iOS screens.
- Take **Compose Multiplatform** when your team knows Compose and Kotlin
  libraries matter.
- Take **Flutter** when one small team wants the same app everywhere soon, and
  fast widget tests matter. The price is a second language and waiting for
  plugins when a platform changes.
