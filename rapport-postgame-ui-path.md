# Rapport postgame UI path

Date: 2026-03-17

## Ce qui est maintenant prouve

- Les types de menus client utiles sont exposes dans [ui_shared.h](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/ui_shared.h):
  - `UIMENU_POSTGAME = 0x4`
  - `UIMENU_WM_QUICKMESSAGE = 0x5`
  - `UIMENU_SCOREBOARD = 0xA`
- Le flow script vanilla de fin de partie est visible dans:
  - [\_menus.gsc](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/dev_env/oat_dump_common_mp/maps/mp/gametypes/_menus.gsc)
  - [\_globallogic.gsc](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/dev_env/oat_dump_common_mp/maps/mp/gametypes/_globallogic.gsc)
- Ce flow vanilla fait:
  - `game["menu_eog_main"] = "endofgame"`
  - `player setclientdvar( "g_scriptMainMenu", game["menu_eog_main"] )`
  - `player openMenu( game["menu_eog_unlock"] )`
- Le desassemblage de `UI_SetActiveMenu` dans [\_ui_main_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src_backup/_ui_main_mp.asm) montre que le moteur ouvre litteralement:
  - `endofgame`
  - `quickmessage`
  - `scoreboard`
- Dans `mod.ff`, ces trois points d'entree sont bien remplaces par le mod:
  - `ui_mp/scriptmenus/misc/endofgame.menu`
  - `ui_mp/scriptmenus/misc/scoreboard.menu`
  - `ui_mp/scriptmenus/commands/wm_quickmessage.menu`

## Ce que montre aussi le draw path client

- Le code de rendu UI dans [\_cg_draw_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src/_cg_draw_mp.asm) lit `ui_showEndOfGame` pendant la logique d'affichage 2D.
- Cela recoupe les chaines extraites du mod:
  - `scoreboard` fait `setdvar ui_showEndOfGame 1`
  - `endofgame` fait `setdvar ui_showEndOfGame 0`
- Donc `ui_showEndOfGame` n'est pas un simple drapeau cosmetique: il participe bien au chemin d'etat UI post-partie.
- Et comme le flow script vanilla cible deja `endofgame`, le fait que le mod remplace ce meme nom de menu est probablement deliberement au coeur de son integration postgame.

## Ce que cela implique pour `sr_votemap`

- `sr_votemap` est compile dans `mod.ff`, au meme niveau que `endofgame`, `scoreboard` et `quickmessage`.
- Le moteur ouvre deja les trois points d'entree stock que le mod remplace.
- L'hypothese la plus solide est donc:
  - `sr_votemap` est atteint depuis cette famille de menus postgame custom
  - probablement via `endofgame`, `scoreboard` ou `quickmessage`
- Je n'ai pas encore retrouve l'instruction texte exacte `open "sr_votemap"` dans les strings dumpables du fastfile.
- Conclusion prudente:
  - l'appartenance de `sr_votemap` au flow postgame custom est tres fortement supportee
  - le pont exact vers `sr_votemap` reste encore a localiser

## Point annexe important

- Le menu vanilla `voteMap` est un autre chemin:
  - il passe par `uiScript "voteMap"`
  - il utilise le catalogue local du client via `UI_LoadArenas()` / `uiMem.mapInfo`
- Donc le navigateur SR ne doit pas etre confondu avec le `votemap.menu` vanilla.
