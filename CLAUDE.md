<!-- golden:start -->
@~/wslprojects/golden-rules/rules/core.md
@~/wslprojects/golden-rules/rules/ui.md
@~/wslprojects/golden-rules/rules/flutter.md
<!-- golden:end -->

# cooking_app

A Flutter Android app that saves recipes from NYT Cooking (or any page with
schema.org Recipe JSON-LD) and shows them offline, with a cooking mode.

## How importing works
- A link arrives from the Share menu (`lib/import/share_receiver.dart`) or the
  + button. `importAndOpen` in `lib/import/import_flow.dart` runs the import.
- `HttpRecipeImporter` fetches the page with a normal browser user-agent and
  `recipe_parser.dart` reads the JSON-LD. Don't spoof crawler user-agents to
  get past paywalls.
- If the recipe comes back incomplete (no ingredients or steps, or an HTTP
  error), `WebViewImportScreen` opens the page in an in-app browser where the
  user can log in, then reads the same JSON-LD with JavaScript.
- Recipes are stored in `recipes.json` and photos in `images/`, both in the
  app documents folder (`RecipeStore`).

## Shopping list
- Ingredients ticked on a recipe go to one list, `shopping_list.json`
  (`ShoppingList`), as names only. It's shared as text, one item per line.
- OurGroceries' MCP server only registers client names it knows, and refuses
  "Kitchen Command". Don't register under another app's name.

## Combined cook
- A recipe's sides are other saved recipes (`Recipe.sides`, by id). Cook opens
  `CombinedCookScreen` if it has any, else `CookingModeScreen`.
- Which sides to cook is chosen there, and remembered (`RecipeSide.picked`).
- `lib/recipes/cook_plan.dart` lists the steps and the waits between them. Only
  times written in a step count; never guess one. Steps that start together
  with the same method and time are one, as they share a tray. Timers go to the
  phone's clock app.
- A step that's only a method and a time reads as something to tick off: "Put in
  the oven", not "Bake for 25 mins" (`startOfStep`). Others stay as written.
- The timer button on a step grows a bar down beside the steps
  (`StepTimerBar`), with a part for each timer to choose, ending level with the
  step it's up at: the step's own times, named after the method, and "Next
  step", the wait worked out from the order. With only one, a tap starts it.
- A running timer is a line at the edge and a countdown. The clock app has the
  alarm and doesn't say if it's stopped there, so hiding one here says so.
- Steps only have drag handles after "Reorder steps", which hides the timers.
- Dragging a step saves the order on the main recipe (`Recipe.stepOrder`), and
  only the order: never times, or steps you didn't drag move too.

## UI design
Design a control before writing it. Words, placement and appearance are the
feature, not polish.
- **Name it with the app's existing words.** Grep the UI strings before
  introducing a term.
- **Name the setting after what's being chosen,** never after one of its
  values.
- **Pick the control by meaning.** A switch turns one thing on or off; a
  choice between named alternatives is a `SegmentedButton`; several of one
  kind are chips.
- **Place it deliberately**, next to related ones, in an order that reads
  naturally.
- **Look at it before calling it done.** Screenshot it on the emulator (see
  `.claude/skills/verify`) and show the user the screenshot.

### Copy
Show, don't tell. No subtitles or helper lines that restate what the UI
already makes evident; add text only when the user can't otherwise know
something. When asked to trim copy, delete it.

## Working rules
- **Build only what was asked.** Suggest extras and wait for a yes.
- **No personal details in the repo:** no names, emails, IP addresses or
  device serials in code, tests, fixtures or docs.
- **Temporary files:** put them in the session scratchpad, and never `rm` a
  path built from a shell variable.
- **Older copies on the phone:** it may still have apps under the old name,
  `com.nicksullivan.cooking_app` and `com.nicksullivan.cooking_app.debug`.
  Never uninstall either unasked: their recipes only move across with Back up
  and Restore.

## Editing
- The codebase is `dart format`-clean and `flutter analyze`-clean; run
  `dart format` on every Dart file you touch, and keep both clean (CI checks
  them).
- Use the Edit tool for Dart changes. Shell patch scripts mangle Dart's `$`
  interpolation and quotes.
- Never `git stash` (or `checkout`) a file to try an alternate version.

## Tests
- Parser tests use small handwritten JSON-LD fixtures. Don't paste real
  recipe pages into the repo.
- `testWidgets` runs in fake async, where real file I/O never completes. Wrap
  store writes in `tester.runAsync`, or use a fake importer that doesn't
  write.

## Releases
- Follow `docs/deployment-rules.md`.
- Every push to `main` deploys to the Play internal track
  (`.github/workflows/release.yml`). CI runs `mise run check` first
  (`dart format`, `flutter analyze` and `flutter test`), so keep it passing on
  `main`.
- Tool versions and tasks are in `mise.toml`, shared by this laptop and CI.
  Change commands there, not in the workflow.
