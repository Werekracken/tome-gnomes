# Testing

How this addon is tested and why. It's also a starting point for testing other Tales of Maj'Eyal (ToME) addons: see [Using this in another addon](#using-this-in-another-addon).

## Intent

The most coverage and impact from a small number of tests. Each test should protect something that matters to players, ideally several things at once, and cost little to keep up to date.

- **Cover what the addon is for first:** it loads, gnomes can be created and played, and their talents and golems work.
- **Then what could spoil a game:** errors, lost or copied items, and changes that reach characters who aren't gnomes.
- **Skip** rare cases with little effect, and anything another test already covers.
- **Test behavior:** an item changes hands without being copied or lost, a talent's bonus goes only to the actors it's meant for.
- **Don't test data:** repeating a race's stat bonuses or a talent's tooltip in a test only means editing them twice.
- **Leave to playtesting:** how things look, balance, and full character creation.

## Running the checks

Run them before committing **and after every ToME update**.

| Check | What it catches | Windows | Linux | CI (Linux) |
|---|---|---|---|---|
| Luacheck | Typos in names, unused code | Yes | Yes | Yes |
| Unit tests | Bugs in the addon's own logic | Yes | Yes | Yes |
| Integration tests | ToME changing something the addon relies on | Yes, needs ToME and its DLCs | No | No |

### Windows

Install LuaJIT with `winget install DEVCOM.LuaJIT`, and put [`luacheck.exe`](https://github.com/lunarmodules/luacheck/releases) in a folder on your PATH. Then this runs everything:

```powershell
powershell -ExecutionPolicy Bypass -File ./Tools/Check.ps1
```

The integration tests look for ToME in the default Steam folder. If yours is elsewhere, set `TOME_DIR` to the folder that contains `t-engine.exe`. If ToME or a DLC they need isn't found, they fail. Without the game, add `-SkipIntegration` to run everything else.

### Linux

Install LuaJIT and Luacheck, for example from your distribution's packages or LuaRocks. Then, from the repo's root folder:

```bash
luacheck .
luajit tests/run.lua unit
```

The integration tests are Windows only (see [Decisions](#decisions)): `tests/support/gamecode.lua` uses Windows paths and Windows' own `tar`.

Linux file names are case-sensitive and Windows' aren't. If a test can't find a file on Linux or CI but passes on Windows, compare the upper and lower case in its name.

## Approach

**Load the real addon files.** Addon files expect globals that only exist inside ToME, such as `loadPrevious`, `Talents` and `game`. `tests/support/engine.lua` supplies small stand-ins, runs the file, and the test calls the function it defined. The addon's code isn't rearranged to suit the tests.

**Write mocks by hand.** A Lua function is just a value in a table, so a mock is a line or two and needs no library:

```lua
local learned = {}
local actor = {learnTalent = function(_, id) table.insert(learned, id) end}
```

**Fail loudly on anything missing.** Using a global with no stub is an error, not a silent `nil`.

**Fail quickly, and say what broke.** LuaUnit's own text checks, such as `assertStrContains`, put the whole text in the failure message. For a large ToME file that takes minutes, which looks like a hang. So checks on ToME's text use `gamecode.assertHas`, which names only what's missing.

**Check the stubs against the game.** The danger with stubs is that ToME changes, they don't, and the tests keep passing. So:

- The integration tests check what the addon takes for granted: function arguments, talent and tree names, starting zones and quests, image folders.
- When the addon wraps a complicated ToME function, its tests are written once, as scenarios in `tests/scenarios`, and run twice: on a short imitation of that function (unit), and on ToME's own code (integration). If the imitation goes stale, the two disagree.

**Read the game's files, don't start the game.** ToME's archives (`.team`, `.teae`, `.teaac`) are zip files. `tests/support/gamecode.lua` reads single files from them with Windows' own `tar`, and can compile individual ToME functions to run in a test. No game code is copied into this repo.

## Decisions

| Decision | Why |
|---|---|
| LuaJIT, not Lua 5.3 or later | ToME embeds LuaJIT 2.0.2 (Lua 5.1). Lua 5.3 and later accept code that breaks in the game. |
| LuaUnit, not busted | LuaUnit is one Lua file, kept in `tests/vendor`. busted needs LuaRocks and compiled modules, which is awkward on Windows. |
| Luacheck lists ToME's globals in `.luacheckrc` | The `--no-global` option hides misspelled names such as `Talnets`. |
| Integration tests are Windows only | That's where this addon is developed and played. Supporting Linux too would mean more code to maintain, and only `tests/support/gamecode.lua` would need to change if that's ever wanted. |
| Integration tests don't run on CI | They need ToME and its DLCs, which can't be put on a public server. |
| Integration tests fail, not skip, when ToME isn't found | A silent failure is worse than not having a test. |
| `tests/`, `Tools/` and this file stay out of the released addon | Players don't need them. An addon is only `init.lua` plus whichever of `data`, `hooks`, `overload` and `superload` it uses: ToME loads nothing else, so copy just those. |

## Adding a test

1. Check that it's worth having (see [Intent](#intent)). Often it's better to widen an existing test.
2. Add it to a file in `tests/unit` or `tests/integration`. If it should run on both an imitation of a ToME function and the real one, add it to `tests/scenarios` instead. List a new file in `tests/run.lua`. To check for something in ToME's text, use `gamecode.assertHas`.
3. If it needs a new stub, keep it to a few lines. If the stub would need ToME's own rules to be useful, run ToME's real function instead (`gamecode.functions`), or leave it to playtesting. The exception is a short imitation of those rules whose scenarios also run on ToME's own code, as in `tests/scenarios`.
4. **Break the addon on purpose and check that the test fails.** For a bug fix, check that it fails without the fix. If other tests already failed too, you may not need the new one.

If integration tests fail after a ToME update, find out what changed:

- A failure in `game_assumptions` names it.
- A failure in the tinker scenarios that the unit suite doesn't have means ToME's code no longer behaves like the imitation, or now uses something the tests don't stub.

Fix the addon and its stub together, then playtest that feature.

## Using this in another addon

1. **Copy as they are:** `tests/vendor`, `tests/support/gamecode.lua`, `Tools/Check.ps1` and `.github/workflows/tests.yml`. If the repo has an `actions.lock`, run `gh actions-lock` to update it.
2. **Copy and trim:** `tests/run.lua`, `tests/support/engine.lua` and `.luacheckrc`. Keep only what that addon uses. If its Luacheck workflow passes `--no-global`, remove that. Copy `tests/support/inventory.lua` only if the addon changes how equipment works. The tests that use it, in `tests/scenarios/tinkers.lua`, are an example of scenarios that run twice. Without any scenarios, remove them from `tests/run.lua`.
3. **Choose the tests.** Read the addon's code and its past bug fixes. Good candidates, best first:
   - `init.lua` turns on every folder the addon uses, and its hooks load its files: if not, the addon silently does nothing
   - what the addon is for, used the way a player would, such as casting each talent
   - ToME functions the addon wraps or replaces, including that they still work for actors it should leave alone
   - every talent, tree, zone, image or DLC class it refers to by name (one or two integration tests can check them all)
   - bugs that were already fixed once, if they could come back and would matter to players
   - with and without each optional DLC
4. **Measure, then trim.** See which of the addon's lines no test runs, and break copies of the addon in realistic ways to see which tests notice. Cover important breakage that nothing catches, and drop tests that catch nothing the others don't. Don't aim for 100%.
5. **Stay small.** An addon with little logic may need only Luacheck, the loading test and the names check.
6. **Adapt this file** to that addon, keeping the intent and decisions unless there's a reason to differ.
