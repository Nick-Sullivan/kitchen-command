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
- `lib/recipes/cook_plan.dart` lists the steps with a timer wherever there's a
  wait. Only times written in a step count; never guess one. Steps that start
  together with the same method and time are one, as they share a tray. Timers
  go to the phone's clock app.
- Dragging a step saves the whole order on the main recipe (`Recipe.stepOrder`),
  each step with how long is left at that point, so it still fits when the
  sides change. A timed step starts where it's dropped and the timers are
  recalculated. A timer stays with the step above it: nothing goes between.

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
- To put a build on the user's phone, see `.claude/skills/push-to-phone`.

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
