## What this is

A HarmonyOS NEXT (stage model, ArkTS) phone app — an iOS-styled calendar + to-do
list with two home-screen widgets (万能卡片). Bundle `com.lee.calendar`. Targets SDK
6.1.0(23), compatible 6.0.2(22). The whole app is one HAP module, `entry`.

## Build

`hvigorw` is on PATH via the SDK command-line-tools, but there is no repo-local
`hvigorw` wrapper — so `ls` in the project root makes it look like there's no build
tooling. There is. Use the scripts (they set `JAVA_HOME` to JDK 17 and call hvigorw):

```bash
./scripts/build-unsigned.sh        # hvigorw assembleHap --no-daemon
                                   # → entry/build/default/outputs/default/entry-default-unsigned.hap
./scripts/build-signed.sh          # unsigned build, then signs with hap-sign-tool
                                   # → entry-default-signed.hap; reads creds from sign.env (outside repo)
hdc install -r <path-to-signed.hap>   # install to a device
```

A clean build takes ~5s. Watch the `@CompileArkTS` task line for errors. The two
widget pages compile into a **separate** card-restricted ArkTS bundle (`ets/widgets.abc`);
a green build of that bundle is the only proof that the card code obeys the ArkTS
card restrictions (see below).

There are no tests. An `ohosTest` target is declared in `entry/build-profile.json5`
but no test sources exist, and `@ohos/hypium`/`@ohos/hamock` are devDependencies only.

## Architecture

The app runs in **two processes** that never share memory — the main UI process
(`EntryAbility`, a `UIAbility`) and the widget provider process
(`CalendarFormAbility`, a `FormExtensionAbility`). They communicate only through two
on-disk `preferences` files:

- `calendar_events` (key `events`) — the JSON array of all `CalendarEvent`s. Source of truth.
- `widget_form_ids` (key `map`) — `formId → formName`, so the app knows which live widgets to push updates to.

Because `preferences` caches per-process, **every cross-process read first calls
`removePreferencesFromCache(...)`** to force a re-read from disk (see `WidgetData.loadEvents`
and `FormIdStore.read`). Forgetting this means a process reads its own stale cache.

### Data layer

- `viewmodel/EventStore.ets` — singleton, `preferences`-backed CRUD over `CalendarEvent`.
  The main UI process owns it; call `init(context)` before use. `add`/`remove` persist immediately.
- `widget/FormIdStore.ets` — the `formId → formName` registry. The widget process writes
  it on add/remove; the main process reads it to know where to push.

### Write → widget refresh flow

1. UI mutates events via `EventStore.add/remove` (in `pages/Index.ets`).
2. `Index.syncWidgets()` calls `WidgetUpdater.refreshAllWidgets(ctx)`.
3. That reads `FormIdStore` for all live widgets, rebuilds data with
   `WidgetData.buildCalendarData` / `buildTodoData`, and `formProvider.updateForm`s each one.

### Widget → app deep-link flow

1. A card calls `postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { targetDate } })`.
2. `EntryAbility.handleWidgetRoute` (on both `onCreate` cold-start and `onNewWant` hot-start)
   parses `want.parameters.params` (a **JSON string**, not an object) and writes the date to
   `AppStorage` under `widgetTargetDate`.
3. `pages/Index.ets` has `@StorageLink('widgetTargetDate') @Watch(...)`; it jumps to that date,
   then **clears the key** so tapping the same date again re-triggers.

## Before writing ArkTS code — consult the Huawei docs first

ArkTS/ArkUI APIs, decorators, and component props are easy to misremember, and wrong
guesses fail `@CompileArkTS`. **Do not guess from memory.** Whenever a change touches an
API, component, decorator, lifecycle callback, or `@kit.*` import you are not 100% sure
about, look it up in the official Huawei developer documentation *before* writing the code,
then verify it compiles with `./scripts/build-unsigned.sh`.

How to use the docs effectively:

- **Start here:** https://developer.huawei.com/consumer/cn/doc/ — the HarmonyOS NEXT
  (API 12+/“5.0”) reference. Make sure the page you land on targets the API version this
  app builds against (SDK 6.1.0(23), compatible 6.0.2(22)); older API-9 “FA model” pages
  describe a different model and will mislead you.
- **Open and read the actual page** with the ChromeDevTools tools (navigate, snapshot) or
  `WebFetch` / Tavily search rather than relying on recall. Prefer an exact phrase search,
  e.g. `site:developer.huawei.com FormExtensionAbility onUpdateForm`.
- **High-traffic references for this repo** (confirm signatures here before editing):
  - ArkUI components & built-in attributes (`@Component`, `@Builder`, layout, `ForEach`).
  - State management decorators (`@State`/`@Prop`/`@Link`/`@StorageLink`/`@Watch`).
  - `@ohos.data.preferences` — the cross-process storage this app is built on.
  - `FormExtensionAbility` / `formProvider` / `formBindingData` — the widget provider APIs.
  - `postCardAction` and the card (“ArkTS 卡片”) capability list & restrictions.
  - `UIAbility` lifecycle (`onCreate`/`onNewWant`) and `Want` parameter parsing.
- **Quote what you found**: when an API choice is non-obvious, leave a short comment or note
  the doc page so the next change can be checked against the same source.

This matters most for the card-restricted ArkTS in the widget pages, where the rules are
stricter (see below) — the card capability docs list exactly which components and APIs are
allowed inside a card.

## ArkTS card restrictions — the sharp edges

The two card UIs (`widget/pages/CalendarCard.ets`, `TodoCard.ets`) run under **restricted
ArkTS**. Keep these invariants or the card bundle won't compile / won't update:

- **`widget/WidgetTypes.ets` must not import any `@kit.*` module.** It holds the shared
  data shapes (`DayVM`, `CalendarCardData`, `TodoCardData`) and the `FORM_NAME_*` constants,
  and it's imported by both the privileged provider code and the restricted card code.
- Card-bound data arrives over IPC as **plain JS objects, not class instances** — cards may
  read fields but must never call methods on them.
- `FORM_NAME_CALENDAR` / `FORM_NAME_TODO` in `WidgetTypes.ets` **must exactly match** the
  `name` fields in `resources/base/profile/form_config.json`. The provider routes on these
  strings to decide calendar-vs-todo.
- `CalendarCard.ets` encodes per-cell render state into its `ForEach` **keys**
  (e.g. `${wIdx}-${idx}-${isToday?1:0}-${hasEvent?1:0}`). This is deliberate: `ForEach`
  reuses items by key, so without state in the key, the red event-dots won't refresh after
  an event is added/removed. Don't "simplify" these keys to plain indices.

## Conventions

- Dates are passed around as `yyyy-MM-dd` strings everywhere; `utils/DateUtil.ets` is the
  only place that does calendar math (`buildMonth`, `format`, `label`).
- iOS-style palette is duplicated as literals in each UI file (`#FF3B30` systemRed accent,
  `#F2F2F7` grouped background, `#1C1C1E` label). There's no shared theme module — match the
  existing constants in `pages/Index.ets` / the card files.
- Errors are logged via `hilog` with a per-file `TAG` and the `%{public}d/%{public}s` pattern,
  then swallowed so widget/data failures never crash the UI. Follow this for new cross-process code.
- UI strings and labels are Chinese; code comments are Chinese. Resource strings live in
  `resources/base/element/string.json`.
