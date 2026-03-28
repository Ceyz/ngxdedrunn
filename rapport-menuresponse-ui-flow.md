# Rapport menu runtime CoD4/CoD4x

Date: 2026-03-17

## Pipeline maintenant prouve

1. Un bouton de menu compile peut executer `scriptMenuResponse "<reponse>"`.
2. Le client CoD4x enregistre bien `scriptmenuresponse` comme commande UI dans [ui_main.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/ui_main.c).
3. Le client-side `Script_ScriptMenuResponse` dans [\_ui_shared.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src_backup/_ui_shared.asm) scanne les configstrings `0x7b2..0x7b2+31`, retrouve l'index du menu actif, puis queue:
   - `cmd mr <serverid> <menuIndex> <response>`
4. Le serveur recoit cette commande dans [g_cmds.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/src/g_cmds.c), fonction `Cmd_MenuResponse_f`.
5. `Cmd_MenuResponse_f` convertit l'index de menu en nom reel via les configstrings `1970 + index`.
6. Le serveur notifie ensuite les scripts avec:
   - `menuresponse(menu_name, response_name)`

## Resolution cote client

- La piece manquante etait cote client, pas cote serveur.
- `scriptMenuResponse` ne pousse pas directement le nom du menu courant.
- Le client retrouve d'abord l'index du menu actif dans les configstrings publies, puis construit la commande reseau `cmd mr %i %i %s`.
- C'est important pour l'analyse parce que:
  - il faut que le menu soit publie/actif dans cette plage de configstrings pour que la reponse fonctionne
  - le nom recu cote script est un nom reconstruit serveur, pas juste un echo aveugle d'une chaine client

## Ce que fait vraiment `openScriptMenu`

- Le nom de la commande est trompeur.
- Dans [cl_main.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/cl_main.c), `openScriptMenu` est enregistre comme commande client.
- Le desassemblage de [\_cl_main_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src_backup/_cl_main_mp.asm) montre que `CL_OpenScriptMenu_f`:
  - verifie `UI_AllowScriptMenuResponse`
  - cherche le premier argument dans les configstrings de menus `0x7b2..0x7d1`
  - si trouve, envoie `cmd mr <serverid> <menuIndex> <response>`
  - sinon, envoie la meme commande avec `menuIndex = -1`
- Cote serveur, [g_cmds.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/src/g_cmds.c) ne remplace l'index en nom de menu que pour `0..31`.
- Donc `openScriptMenu -1 vipmenu` ne veut pas dire "ouvre un menu nomme vipmenu" au sens moteur strict.
- Cela veut plutot dire:
  - envoie une `menuresponse` libre au serveur
  - avec `menu_name = "-1"` et `response_name = "vipmenu"`
- Interpretation pratique:
  - `openScriptMenu` peut servir de canal de hotkeys / pseudo-commandes script
  - il ne faut pas le confondre avec l'ouverture visuelle d'un popup scriptmenu

## Popup scriptmenus: preload + attente runtime

- Le client a bien un vrai pipeline de popup scriptmenus dans [\_cg_servercmds_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src/_cg_servercmds_mp.asm).
- Ce fichier montre:
  - `CG_SetConfigValues` charge les menus publies en configstrings `1970..2001` via `Load_ScriptMenu`
  - `CG_DeployServerCommand` tente ensuite `UI_PopupScriptMenu(localClientNum, menuName, flag)`
  - si l'ouverture echoue, le client memorise le popup dans `cg_waitingScriptMenu`
  - `CG_CheckOpenWaitingScriptMenu` reessaie plus tard
- La structure d'attente peut maintenant etre deduite:
  - `name[0x40]`
  - `index/int token` a `+0x40`
  - `flag` a `+0x44`
- Consequence pour `sr_votemap`:
  - si `sr_votemap` passe par ce chemin, il peut etre precharge puis popup plus tard
  - si on ne le voit pas dans les dumps de menus actifs, il peut etre:
    - publie seulement de facon transitoire
    - ou ouvert depuis un autre shell compile classique

## Ce que `precachemenu` et `openmenu` impliquent

- Le cote script serveur resserre encore le modele.
- Dans [\_g_scr_main_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/src/asmsource/_g_scr_main_mp.asm), `GScr_PrecacheMenu`:
  - verifie d'abord si le menu existe deja en configstrings `0x7b2..0x7d1`
  - sinon l'insere dans le premier slot vide
  - echoue si les `32` slots sont deja occupes
- Dans [\_g_client_script_cmd_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/src/asmsource/_g_client_script_cmd_mp.asm), `PlayerCmd_OpenMenu` appelle `GScr_GetScriptMenuIndex` avant d'ouvrir le menu chez le client.
- Donc, si `sr_votemap` etait ouvert par un simple `player openMenu("sr_votemap")`:
  - il devrait avoir ete precache/publie dans la meme table `1970..2001`
- Comme mes dumps n'ont toujours pas montre `sr_votemap` dans cette table, le scenario le plus probable devient:
  - soit une publication tres transitoire que je n'ai pas encore capturee
  - soit un autre chemin d'ouverture que le `openMenu` script classique
  - soit un navigateur SR imbrique dans une coque compilee deja publiee sous un autre nom

## Contrat script cote serveur

- La doc [SCRIPT_NOTIFIES.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/scriptdocumentation/SCRIPT_NOTIFIES.md) confirme:
  - evenement: `menuresponse`
  - arguments: `string menu_name, string response_name`
- Un exemple loose deja present dans l'installation montre bien le pattern attendu:
  - [mp_vc_bouncezor.gsc](Z:/Steam/steamapps/common/Call%20of%20Duty%204/scripts/mp_vc_bouncezor.gsc)
  - `who openMenu("bouncezor_music");`
  - `self waittill("menuresponse", menu, response);`

## Ce que cela prouve pour `sr_votemap`

- `sr_votemap` est un vrai menu runtime scriptmenu, pas juste une liste statique.
- Les clics ne passent pas par le mecanisme vanilla `uiScript "voteMap"`.
- Ils doivent arriver dans une logique script/compilee sous la forme:
  - `menuresponse("sr_votemap", "select:0")`
  - `menuresponse("sr_votemap", "vote:map")`
  - etc.

## Difference avec le vote vanilla

- Le vote vanilla `votemap.menu` utilise `uiScript "voteMap"` dans [ui_main.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/ui_main.c).
- Ce code construit:
  - `callvote map <uiMem.mapInfo[ui_currentNetMap].mapName>`
- Donc le vote vanilla depend du catalogue de maps du client (`UI_LoadArenas()`, `uiMem.mapInfo`), pas d'un flux runtime equivalent a `sr_votemap`.

## Integration UI autour de la fin de partie

- Dans [mod.ff](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/mod.ff), le mod fournit aussi:
  - `ui_mp/scriptmenus/misc/endofgame.menu`
  - `ui_mp/scriptmenus/misc/scoreboard.menu`
  - `ui_mp/scriptmenus/commands/wm_quickmessage.menu`
- Les types de menus relies a ce flow sont exposes dans [ui_shared.h](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/ui_shared.h):
  - `UIMENU_POSTGAME`
  - `UIMENU_WM_QUICKMESSAGE`
  - `UIMENU_SCOREBOARD`
- Le desassemblage de `UI_SetActiveMenu` dans [\_ui_main_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src_backup/_ui_main_mp.asm) montre que le moteur ouvre bien `endofgame`, `quickmessage` et `scoreboard` par ces points d'entree.
- Les chaines extraites montrent:
  - `scoreboard` fait `setdvar ui_showEndOfGame 1` puis se ferme
  - `endofgame` remet `ui_showEndOfGame 0` puis se ferme
- Le draw path client dans [\_cg_draw_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src/_cg_draw_mp.asm) lit aussi `ui_showEndOfGame` pendant sa logique UI 2D.
- Inference forte:
  - le navigateur `sr_votemap` appartient probablement a la meme famille de menus post-game custom
  - le point d'entree exact vers `sr_votemap` reste a localiser

## Conclusion pratique

- Le transport moteur/UI est maintenant compris de bout en bout.
- Le verrou restant n'est plus "comment le clic arrive-t-il au script ?".
- Le vrai verrou restant est:
  - localiser la logique qui remplit le catalogue runtime de `sr_votemap`
  - ou valider en live quel menu ouvre effectivement `sr_votemap`
