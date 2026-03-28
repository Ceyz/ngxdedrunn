# CoD4 / CoD4x Modding Knowledge Base

Reference document for building a Claude Code skill for CoD4 mod scripting.
Distilled from the ngx_deathrun project (SR-Deathrun mod on CoD4x).

---

## 1. GSC Scripting Fundamentals

### Language basics
- Extension: `.gsc` (server scripts), `.gsx` (CoD4x extension bootstrap)
- C-like syntax, no classes, function-pointer callbacks via `::funcName`
- Threading: `thread funcName()` spawns async, `wait <seconds>` pauses current thread
- Lifecycle: `self endon("event")` kills thread when entity fires that event

### Common API patterns
```gsc
// Events
level waittill("round_started");
level notify("custom_event", data);
self waittill("menuresponse", menu, response);

// Player queries
getAllPlayers()              // all connected
getPlayingPlayers()          // sessionstate == "playing"
getDeadPlayers()             // sessionstate == "dead"
self isAllies() / isAxis()   // team checks

// DVARs
setDvar("name", "value");           // server-wide
getDvar("name");                     // read server dvar
getDvarInt("name");
self setClientDvar("name", "value"); // push to one client

// Assets (must be called during init, before gameplay)
precacheItem("weapon_name");
precacheShader("shader_name");
precacheModel("model_name");
precacheMenu("menu_name");      // reserves a scriptmenu configstring slot

// HUD
hud = newHudElem();              // world HUD
hud = newClientHudElem(self);    // per-player HUD
hud.x = 320; hud.y = 240;
hud.fontScale = 1.4;
hud.font = "objective";
hud setText("text");
hud setShader("shader_name", w, h);
hud fadeOverTime(duration);
hud moveOverTime(duration);
hud destroy();

// Weapons
self giveWeapon("weapon_mp", camo);
self takeWeapon("weapon_mp");
self switchToWeapon("weapon_mp");

// Map transitions
setDvar("sv_mapRotation", "gametype deathrun map mp_dr_trench");
exitLevel(false);
```

### Event system (SR framework)
```gsc
event("map", ::onMapLoad);       // runs at map load
event("spawn", ::onPlayerSpawn); // runs on each spawn
event("death", ::onPlayerDeath); // runs on death
menu("sr_votemap", "open", ::onVoteOpen);           // menu callback
menu_multiple("sr_votemap", "select", ::onSelect);  // multi-response
```

### Include system
```gsc
#include braxi\_common;
#include sr\sys\_events;
#include sr\utils\_hud;
```
CoD4x resolves includes from: mod folder (`fs_game`) > game root > `raw/` folder.

---

## 2. Menu System Architecture

### The scriptmenu pipeline (proven end-to-end)
1. **Precache**: `precacheMenu("menu_name")` writes the name into configstrings `1970..2001` (max **32 slots**)
2. **Load**: client loads loose `.menu` file from `ui_mp/scriptmenus/<name>.menu` (supports `main/<name>.menu` subpaths)
3. **Open**: server calls `self openMenu("menu_name")` — resolves configstring index, sends command to client
4. **Click**: client button uses `scriptMenuResponse "<response>"` — client resolves menu name to configstring slot, sends `cmd mr <serverid> <menuIndex> <response>`
5. **Receive**: server reconstructs menu name from index, fires `menuresponse(menu_name, response_name)` to scripts

### Critical constraints
- **32 slot hard limit**: `precacheMenu()` raises `too many menus precached` if all slots full. Every precached name burns a slot.
- **Name must match everywhere**: the configstring publish name, the loose file path (`ui_mp/scriptmenus/<name>.menu`), and the `menuDef { name "<name>" }` inside the file must all agree. Mismatch = menu opens but immediately closes (cursor flash).
- **`main/` prefix menus**: file goes in `ui_mp/scriptmenus/main/foo.menu`, menuDef name is `"main/foo"`, precache is `precacheMenu("main/foo")`.
- **openScriptMenu transport**: `openscriptmenu -1 <response>` is a generic client→server hotkey channel, NOT a visible menu. The server receives `menuresponse("-1", "<response>")`.
- **Vanilla menus in `common_mp.ff`**: `callvote`, `changemap`, `scoreboard`, `endofgame`, `quickmessage` — the mod overrides these via `mod.ff`.

### Menu file format (.menu)
```c
{
  menuDef {
    name "main/sr_adminmap"
    rect 0 0 640 480 HORIZONTAL_ALIGN_FULLSCREEN VERTICAL_ALIGN_FULLSCREEN
    fullScreen 1
    focusColor 1 1 1 1
    style WINDOW_STYLE_FILLED
    border 0
    backcolor 0 0 0 0.85

    itemDef {
      text "Load Map"
      type ITEM_TYPE_BUTTON
      rect 100 400 120 20
      textscale 0.3
      textstyle ITEM_TEXTSTYLE_SHADOWED
      forecolor 1 1 1 1
      visible 1
      action { scriptMenuResponse "vote:map"; }
    }
  }
}
```

### Dynamic text in menus
- Use dvars: `dvar "sr_vote_title"` in the menu, set from script with `setDvar("sr_vote_title", "Admin")`
- Entry slots populated at runtime via `sr_votemap_0` through `sr_votemap_23` dvars

---

## 3. Fastfile (mod.ff) Rules

### Structure
- Header: `IWffu100`, zlib stream starts at byte 12
- Contains compiled menus, rawfiles, localized strings, techsets, images (references)
- Tools: OpenAssetTools (`Linker.exe`, `ImageConverter.exe`) can list/dump assets

### Binary patching rules (CRITICAL)
- **Safe**: same-length in-place string replacements within the decompressed blob, then recompress
- **UNSAFE**: inserting shorter/longer strings without rebuilding offsets → corrupts the fastfile, server hangs on startup (UDP port opens but no response to getstatus/RCON)
- Always keep a `.bak` before any patch
- Fastfile size change triggers client re-download (server publishes size in `sv_referencedFFCheckSums`)

### Assets confirmed in this mod's mod.ff
| Type | Names |
|------|-------|
| menu | `sr_votemap`, `endofgame`, `scoreboard`, `clientcmd` |
| menulist | `ui_mp/scriptmenus/main/sr_votemap.menu`, `misc/endofgame.menu`, `misc/scoreboard.menu`, `misc/clientcmd.menu` |

---

## 4. File Resolution & Layout

### Dual location model
| Location | Contains |
|----------|----------|
| **Mod root** (`Mods/ngx_deathrun/`) | `mod.ff`, IWDs, mod GSC scripts (`sr/`, `deathrun/`, `braxi/`, `maps/mp/`), configs |
| **Game root** (`Call of Duty 4/`) | Loose overrides (`scripts/`, `maps/mp/gametypes/`, `ui_mp/`), usermaps, vanilla fastfiles |
| **Raw folder** (`Call of Duty 4/raw/`) | Gametype bootstrap files — upstream SR build copies here |

### Resolution order for GSC/menus
1. `fs_game` (mod folder)
2. Game root
3. `raw/` folder
4. IWDs / fastfiles

**Important**: if a script is referenced from mod code, it must be findable under `fs_game`. Placing it only in the game root sometimes fails. Mirror to both if unsure.

### CoD4x bootstrap
- `_callbacksetup.gsx` in `maps/mp/gametypes/` — CoD4x loads `.gsx` before `.gsc`
- Must exist in the game root OR mod folder for the gametype to find it

---

## 5. Admin System Lessons Learned

### What works reliably
- **Chat commands** (`!map`, `!changemap`, `!restart`, etc.) registered via `sr/commands/_admin.gsc` — most stable admin path
- **`sr_votemap` in admin mode** — the compiled menu shell from mod.ff with runtime-populated entries. Clicks go through the proven `scriptMenuResponse` → `menuresponse` pipeline.
- **Server-pushed key binds**: `self setClientDvar("bind_key", "say !adminmenu")` on connect/spawn

### What failed (admin menu attempts)
| Approach | Failure mode |
|----------|-------------|
| Custom `ngx_admin_main` menu module with `maps\mp\ngx_admin\_menu::init()` | Crashed `cod4x18_dedrun.exe` on startup (`libstdc++-6.dll` fault). Too many precached pages burned all 32 scriptmenu slots. |
| Patching `mod.ff` ESC menu to `open ngx_admin_mai` | Name/path/configstring mismatch → cursor flash, immediate close |
| `openScriptMenu` with fake menu names (`-1`, `y`) via SR event system | SR's `menu()` precaches the name arg, burned scriptmenu slots on non-menu strings |
| Wiping `level.menus["sr_votemap"]` in `_menus.gsc` then re-registering | Destroyed the handlers registered by `_vote.gsc::initVote()` — menu opens but clicks do nothing |

### What finally worked: `sr_adminmap`
- Separate menu identity `main/sr_adminmap` with static admin labels
- Registered alongside `sr_votemap` in `_vote.gsc` with same callback structure
- Admin access via NGX dvar allowlist (`ngx_admin_share`, `ngx_admin_guids` with `ip:<addr>` for GUID-less sessions)
- Map loads via `!map` chat command (triggers `adminRotateToMap()`)
- Admin key bound server-side from `ngx_admin_bind_key` dvar

### NGX admin config (ngx_admin.cfg)
```cfg
set ngx_admin_first_is_host "0"
set ngx_admin_guids "ip:192.168.1.61"
set ngx_admin_share "1"
set ngx_admin_bind_key "p"
set ngx_admin_bind_persist "1"
```

---

## 6. Server Infrastructure

### Launch chain
1. `start-server.ps1` generates `server_runtime.cfg` (execs `mod.cfg`, `deathrun.cfg`, `ngx_admin.cfg`, sets rotation)
2. Launches `cod4x18_dedrun.exe +exec server_runtime.cfg`
3. Probes UDP with `getstatus` to confirm readiness
4. Requires: `gsclib.dll` in `plugins/`, MinGW runtime DLLs in game root

### Map rotation
- `validated_maps.txt` → safe boot rotation (currently 203 maps)
- `server_rotation_all.txt` → full installed catalog for admin/vote
- `rotation_cursor.txt` → chunked rotation state across restarts (20 maps per chunk)
- Boot map = first entry in validated list, launched via `map "<name>"` not `map_rotate`

### Port layout (same-PC hosting)
- Server: UDP `28960` (internet) or `28961` (local test)
- Client: different port to avoid collision

### Known crash triggers
- Maps exceeding `1000 xmodel` limit (e.g., `mp_dr_climb`)
- Map scripts referencing missing BSP entities (fixed via optional guards in map GSC)
- Missing `codescripts/delete.gsx` → add shim in `main_shared/`
- `sv_wwwDlDisconnected` must be `"0"` to prevent FastDL disconnects

---

## 7. SR Deathrun Mod Structure

### Script tree
```
deathrun/
  _mod.gsc            # Main init, starts 20+ subsystems
  game/
    _callbacks.gsc     # Connect/disconnect/damage/death/spawn hooks
    _game.gsc          # Match state, activator picking, AFK detection
    _match.gsc         # Ready-up → Playing → Round End flow
    _map.gsc           # Map init, rotation, voting
    _menus.gsc         # Menu precaching (CAREFUL: don't wipe level.menus)
    _order.gsc         # Endmap trigger queue
    _rtd.gsc           # Roll-the-Dice random effects
    _leaderboards.gsc  # Per-mode/way tracking, MySQL fallback
  player/
    _settings.gsc      # 31 player settings via stats
    run/_main.gsc      # Speedrun modes (190/210/Portal/Defrag)
    huds/_player.gsc   # In-game HUD
  commands/
    _deathrun.gsc      # /speed, /life, /activator, /rtd, /points
sr/
  sys/_events.gsc      # Event registration framework
  sys/_admins.gsc      # Admin role system (MySQL-backed)
  sys/_mysql.gsc       # DB layer (hardened for no-.env boot)
  game/_vote.gsc       # sr_votemap + sr_adminmap handler
  game/_bhop.gsc       # Bunny hop (only for explicit Bhop mode)
  commands/_admin.gsc  # !map, !changemap, !restart, !adminmenu, etc.
  commands/_misc.gsc   # Player commands
  utils/_common.gsc    # Utility functions
braxi/
  _common.gsc          # Bounce effects, collision, player queries
  _dvar.gsc            # DVAR initialization
```

### Game modes
| Mode | Stat 1700 | Description |
|------|-----------|-------------|
| 190 | 1 | Original CoD4 physics |
| 210 | 2 | Newer physics |
| Portal | - | Portal mechanic |
| Defrag | - | Defrag mechanic |

### Special round types
- **Free-run**: no traps, knife only (1% chance or forced round 1)
- **RTD**: random powerup weapon (20+ weighted effects)

---

## 8. Common Pitfalls & Rules

1. **Never burn scriptmenu slots on non-menu strings** — `sr\sys\_events::menu()` precaches the name argument
2. **Never wipe `level.menus["sr_votemap"]`** after `_vote.gsc::initVote()` registered callbacks
3. **Never re-enable `maps\mp\ngx_admin\_menu::init()`** — it crashes the dedicated server
4. **Prefer chat commands for admin actions** — most stable path, no menu slot cost
5. **Always precache menus during init**, not dynamically at runtime
6. **Bhop**: `dr_bunnyhoop_pro 1` alone does NOT enable bhop in Deathrun mode — `isBhop()` only returns true for explicit Bhop gametype. Don't override this; upstream SR is correct.
7. **Fastfile patching**: same-length replacements ONLY, always backup first
8. **Mirror scripts to both mod root AND game root** when resolution is uncertain
9. **Map validation**: not all downloaded maps are stable — some crash on xmodel limits or missing BSP entities. Use `validated_maps.txt` gating.
10. **MySQL optional**: server boots without `.env`/MySQL, but persistence (ranks, leaderboards, admin auth) degrades to local file fallback

---

## 9. Reverse Engineering Tools

| Tool | Location / Usage |
|------|-----------------|
| OpenAssetTools | `_codex_map_sync/research/dev_env/oat/` — list/dump mod.ff assets |
| `inspect-mod-fastfile.py` | Regenerates asset list, decompressed zone, ordered strings TSV |
| `search-fastfile-strings.py` | Context search in decompressed fastfile string dump |
| `invoke-cod4-rcon.ps1` | Local RCON helper |
| `dump-server-menus.ps1` | Dump active configstring menu slots |
| `validate-server-maps.ps1` | Probe maps for stability, update validated_maps.txt |

---

## 10. External References

- CoD4x docs: [Script locations](https://raw.githubusercontent.com/callofduty4x/cod4x-docs/master/modding/scriptingguide/script-locations.md), [Overriding scripts](https://raw.githubusercontent.com/callofduty4x/cod4x-docs/master/modding/scriptingguide/overriding-scripts.md)
- Bot Warfare (reference mod with in-game menu): [GitHub](https://github.com/ineedbots/iw3_bot_warfare)
- SR-Deathrun upstream: [Iswenzz GitHub](https://github.com/Starter-Pack/SR-Deathrun)
- CoD4x Server source: client/server C source used for menu pipeline reverse engineering

---

## 11. Recent NGX Findings (2026-03-28)

- `Customize > Weapons` can crash the dedicated natively even when there is no clean GSC runtime error. In this build, `getWeaponModel("saw_mp")` is one confirmed crash point during `sr/player/customize/_weapon.gsc` precache. Safe workaround: keep the weapon selectable but return `""` as preview model fallback for problematic items such as `saw_mp` and `tomahawk_mp`.
- Invalid customize items can also hard-stop startup earlier with `unknown item '<name>'` during `sr/player/customize/_main::initCustomize()`. The four custom items that were confirmed unsafe in this build are `rw1_mp`, `p99_mp`, `fc4_870_mp`, and `iw_zapper_mp`.
- The live startup log that mattered during debugging was `Mods/ngx_deathrun/qconsole.log`. `main/qconsole.log` stayed stale and was misleading, so always check the mod-local log first when `logfile 2` is enabled.
- Not every red asset error is fatal. For example, `Could not load xmodel "body_complete_sp_usmc_zach"` appeared during startup probes while the dedicated server still completed boot and answered `getstatus`.
- Custom asset imports from `xm_mod` are not trustworthy just because `Unlinker --list mod.ff` shows the asset names. A fastfile can contain `xmodel/material/image` references such as `plr_terry_peely` and `peely_body` while the underlying image data is still missing, which crashes the client on connect with `Couldn't load image '<name>'`.
- Restoring `mod.ff.bak-20260328-1502` removed the broken custom character imports and restored client connectivity. Keep `mod.ff.bak-20260328-155448-clientbroken` only as a forensic snapshot of the broken custom-content build.
