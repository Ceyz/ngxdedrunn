# Rapport callvote vs sr_votemap

Date: 2026-03-17

## Vanilla CoD4 (`common_mp.ff`)

- Le fastfile vanilla [common_mp.ff](Z:/Steam/steamapps/common/Call%20of%20Duty%204/zone/french/common_mp.ff) contient bien:
  - `menu, callvote`
  - `menu, changemap`
  - `menu, changegametype`
  - `menu, kickplayer`
  - `menulist, ui_mp/scriptmenus/callvote.menu`
  - `menulist, ui_mp/scriptmenus/votemap.menu`
- Le menu de classe vanilla contient un bouton qui fait:
  - `open "callvote"`
- Le menu `callvote` vanilla propose:
  - vote direct `cmd callvote map_restart`
  - vote direct `cmd callvote map_rotate`
  - ouverture de `changemap`
  - ouverture de `changegametype`
  - ouverture de `kickplayer`
- Le sous-menu `changemap` vanilla contient:
  - `maplist`
  - un bouton `@MPUI_VOTE`
  - l'action `uiScript "voteMap"`
- Le sous-menu `changegametype` vanilla contient:
  - `maplist2`
  - un bouton de vote
  - l'action `uiScript "voteTypeMap"`

## Mod SR / Deathrun (`mod.ff`)

- Le fastfile du mod [mod.ff](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/mod.ff) contient:
  - `menu, sr_votemap`
  - `menulist, ui_mp/scriptmenus/main/sr_votemap.menu`
  - `menu, endofgame`
  - `menu, scoreboard`
  - `menu, quickmessage`
- Je n'y retrouve pas:
  - `menu, callvote`
  - `menu, changemap`
  - `menu, changegametype`
  - `menu, kickplayer`
  - `menulist, ui_mp/scriptmenus/callvote.menu`
  - `menulist, ui_mp/scriptmenus/votemap.menu`
  - `uiScript "voteMap"`
  - `uiScript "voteTypeMap"`
  - `@MPUI_CALL_VOTE`
  - `@MPUI_CHANGE_MAP`
  - `@MPUI_CHANGE_GAME_TYPEMAP`
- A la place, `sr_votemap` expose:
  - `sr_vote_page`
  - `sr_vote_search`
  - `sr_vote_selected`
  - `sr_votemap_`
  - `select:0..23`
  - `vote:map`
  - `vote:endmap`
  - `vote:src`
  - `vote:add10`
  - `vote:add20`

## Runtime serveur

- Le serveur local publie toujours `callvote` dans les configstrings actifs.
- Il ne publie pas `sr_votemap` comme menu actif direct.

## Interpretation la plus solide maintenant

- `sr_votemap` ne ressemble plus a un remplacement direct du `callvote.menu` vanilla.
- Le parallele le plus proche est plutot:
  - vanilla: `callvote.menu` -> `changemap` -> `uiScript "voteMap"` / `votemap.menu`
  - mod SR: couche custom `sr_votemap.menu` avec selection dynamique + actions `vote:*`
- La lecture la plus prudente est donc:
  - le `callvote` vanilla existe probablement encore a cote
  - le navigateur SR de vote map est une couche custom distincte
  - cette couche est probablement entree via le flow SR / end-of-game / menu custom du mod, pas necessairement par le `callvote` vanilla racine

## Ce que le code CoD4x prouve maintenant

- Cote client, `uiScript "voteMap"` est implemente dans [ui_main.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/ui_main.c) comme:
  - `callvote map <uiMem.mapInfo[ui_currentNetMap].mapName>`
- Donc le `votemap.menu` vanilla utilise le catalogue de maps du client (`uiMem.mapInfo`, charge via `UI_LoadArenas()`), pas une liste dynamique arbitraire poussee par le serveur.
- A l'inverse, les boutons de `sr_votemap` sont en `scriptMenuResponse`, pas en `uiScript "voteMap"`.
- Cote serveur, [g_cmds.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/src/g_cmds.c) montre que `scriptMenuResponse` devient:
  - resolution du nom de menu via configstrings `1970 + index`
  - notify script `menuresponse(menu_name, response_name)`
- La doc [SCRIPT_NOTIFIES.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/scriptdocumentation/SCRIPT_NOTIFIES.md) confirme ce contrat.

## Ce que cela implique pour les maps

- Vanilla:
  - le navigateur `changemap` / `votemap.menu` vote pour une map issue du catalogue UI local du client
- SR / Deathrun:
  - le navigateur `sr_votemap` est un menu runtime scriptmenu avec `menuresponse("sr_votemap", "...")`
  - les entrees de maps visibles dans SR sont donc alimentees par la logique runtime du mod, pas par le mecanisme vanilla `maplist` / `voteMap`
- Conclusion pratique:
  - rendre une map chargeable par le serveur n'est pas suffisant pour garantir sa presence dans le navigateur SR
  - pour que le navigateur SR voie plus de maps, il faut trouver ou le mod remplit le catalogue runtime de `sr_votemap`
  - cote vanilla, un joueur qui n'a pas encore la map localement ne devrait pas la voir dans `changemap` / `votemap`, puisque ce navigateur depend du catalogue UI du client
  - donc le FastDL peut permettre de jouer la map ensuite, sans pour autant garantir qu'elle apparaisse avant telechargement dans les menus de vote vanilla

## Nouveau point d'integration probable

- Le mod ne surcharge pas seulement le vote map: il remplace aussi:
  - `quickmessage`
  - `endofgame`
  - `scoreboard`
- Les chaines compilees montrent:
  - `scoreboard` fait `setdvar ui_showEndOfGame 1`
  - `endofgame` fait `setdvar ui_showEndOfGame 0`
- L'inference la plus solide est maintenant:
  - `sr_votemap` appartient a cette famille de menus post-game / scoreboard custom
  - meme si je n'ai pas encore retrouve l'instruction exacte `open "sr_votemap"` dans le dump

## Implications pour l'integration des maps

- Voir une map dans le navigateur SR de vote depend probablement du catalogue runtime alimente par le mod, pas seulement de `sv_mapRotation`.
- Le fait qu'une map soit chargeable par le serveur ne garantit donc pas, a lui seul, sa presence dans le vote SR.
- Le menu admin ingame reste important parce qu'il permet de charger directement toute map installee meme si la couche SR ne l'expose pas encore.
