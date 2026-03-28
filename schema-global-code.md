# Schema global du code et des assets

Date: 2026-03-17

## Idee generale

Le projet n'est pas un "repo de mod" classique avec tout au meme endroit.
Il faut raisonner sur **deux racines principales**:

1. La racine du jeu:
   - [Z:\Steam\steamapps\common\Call of Duty 4](Z:/Steam/steamapps/common/Call%20of%20Duty%204)
2. Le dossier du mod:
   - [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun)

## Vue architecture

```mermaid
flowchart TD
    game["Game Root\nCall of Duty 4/"]
    moddir["Mods/ngx_deathrun/\nserver scripts + reports + mod.ff"]
    loose["Loose overrides in Game Root\nmaps/ + scripts/ + ui_mp/"]
    usermaps["usermaps/\ncustom maps folders"]
    zone["zone/french/common_mp.ff\nvanilla UI/assets"]
    modff["Mods/ngx_deathrun/mod.ff\ncompiled SR UI + assets"]
    iwd["Mods/ngx_deathrun/*.iwd\nimages/sounds/weapons"]
    tools["Research/dev env\n_codex_map_sync/research/"]
    cod4x["Upstream sources\nCoD4x_Client_pub + CoD4x_Server"]
    server["start-server.ps1\nserver_runtime.cfg\nrotation files"]
    client["iw3mp.exe / CoD4x client-server runtime"]
    admin["NGX admin menu\nloose GSC + scriptmenu"]

    game --> moddir
    game --> loose
    game --> usermaps
    game --> zone
    moddir --> modff
    moddir --> iwd
    moddir --> server
    moddir --> tools
    tools --> cod4x
    server --> client
    loose --> client
    zone --> client
    modff --> client
    usermaps --> client
    admin --> loose
```

## Ou se trouve quoi

### 1. Racine du jeu

- [Z:\Steam\steamapps\common\Call of Duty 4\maps](Z:/Steam/steamapps/common/Call%20of%20Duty%204/maps)
  - loose map scripts / loose gametype hooks
  - notre override CoD4x est dans [Z:\Steam\steamapps\common\Call of Duty 4\maps\mp\gametypes\_callbacksetup.gsx](Z:/Steam/steamapps/common/Call%20of%20Duty%204/maps/mp/gametypes/_callbacksetup.gsx)
  - notre logique admin ingame est dans [Z:\Steam\steamapps\common\Call of Duty 4\maps\mp\ngx_admin\_menu.gsc](Z:/Steam/steamapps/common/Call%20of%20Duty%204/maps/mp/ngx_admin/_menu.gsc)
- [Z:\Steam\steamapps\common\Call of Duty 4\scripts](Z:/Steam/steamapps/common/Call%20of%20Duty%204/scripts)
  - scripts loose globaux / map-specific
  - notre catalogue genere est dans [Z:\Steam\steamapps\common\Call of Duty 4\scripts\mp\ngx_admin_generated.gsc](Z:/Steam/steamapps/common/Call%20of%20Duty%204/scripts/mp/ngx_admin_generated.gsc)
- [Z:\Steam\steamapps\common\Call of Duty 4\ui_mp\scriptmenus](Z:/Steam/steamapps/common/Call%20of%20Duty%204/ui_mp/scriptmenus)
  - menus loose
  - notre menu admin genere est dans [Z:\Steam\steamapps\common\Call of Duty 4\ui_mp\scriptmenus\ngx_admin_mapmenu.menu](Z:/Steam/steamapps/common/Call%20of%20Duty%204/ui_mp/scriptmenus/ngx_admin_mapmenu.menu)
- [Z:\Steam\steamapps\common\Call of Duty 4\usermaps](Z:/Steam/steamapps/common/Call%20of%20Duty%204/usermaps)
  - maps custom telechargees et partagees par FastDL
- [Z:\Steam\steamapps\common\Call of Duty 4\zone\french\common_mp.ff](Z:/Steam/steamapps/common/Call%20of%20Duty%204/zone/french/common_mp.ff)
  - base vanilla pour comparer les menus stock (`callvote`, `votemap`, `endofgame`, etc.)

### 2. Dossier du mod

- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\mod.ff](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/mod.ff)
  - coeur compile du mod
  - contient `sr_votemap`, `sr_leaderboard`, `sr_customize`, `quickmessage`, `endofgame`, `scoreboard`
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_images.iwd](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_images.iwd)
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_sounds.iwd](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_sounds.iwd)
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\start-server.ps1](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/start-server.ps1)
  - genere `server_runtime.cfg`
  - genere le menu admin ingame
  - construit la rotation de maps
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\sync-deathrun-maps.ps1](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/sync-deathrun-maps.ps1)
  - remplit `usermaps/`
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\fastdl-server.ps1](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/fastdl-server.ps1)
  - sert les fichiers depuis ton PC
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\memory.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/memory.md)
  - journal central de reverse et d'architecture

### 3. Environnement de recherche

- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\dev_env](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/dev_env)
  - dumps OpenAssetTools
  - strings ordonnees du fastfile
  - `oat_dump_mod/`
  - `oat_dump_common_mp/`
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\sources\CoD4x_Client_pub](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub)
  - source client/UI
- [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\sources\CoD4x_Server](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server)
  - source serveur + doc `menuresponse`

## Schema runtime des menus

```mermaid
flowchart TD
    endgame["Vanilla server scripts\n_globallogic/_menus"]
    dvar["g_scriptMainMenu = endofgame\nintermission"]
    engine["Engine UI state\nUIMENU_POSTGAME / SCOREBOARD / QUICKMESSAGE"]
    stock["Stock menu names\nendofgame / scoreboard / quickmessage"]
    modui["mod.ff overrides same names\n+ sr_votemap"]
    click["scriptMenuResponse"]
    hotkey["openScriptMenu -1 <response>\nclient hotkey transport"]
    mr["cmd mr <serverid> <menuIndex> <response>"]
    notify["server menuresponse(menu,response)"]
    popup["server -> client popup scriptmenu path"]
    waitbuf["cg_waitingScriptMenu\nname[0x40] + index + flag"]
    handler["unknown SR runtime handler\nstill to locate"]

    endgame --> dvar
    dvar --> engine
    engine --> stock
    stock --> modui
    modui --> click
    hotkey --> mr
    click --> mr
    mr --> notify
    notify --> popup
    popup --> waitbuf
    waitbuf --> popup
    notify --> handler
    popup --> handler
```

## Endroits prioritaires selon la question

- Si la question est "pourquoi une map n'apparait pas dans le vote ?"
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\rapport-fastfile-votemap.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/rapport-fastfile-votemap.md)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\rapport-menuresponse-ui-flow.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/rapport-menuresponse-ui-flow.md)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\rapport-postgame-ui-path.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/rapport-postgame-ui-path.md)
- Si la question est "comment une map est rendue jouable ?"
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\sync-deathrun-maps.ps1](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/sync-deathrun-maps.ps1)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\start-server.ps1](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/start-server.ps1)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\usermaps](Z:/Steam/steamapps/common/Call%20of%20Duty%204/usermaps)
- Si la question est "comment l'admin menu est injecte ?"
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\maps\mp\gametypes\_callbacksetup.gsx](Z:/Steam/steamapps/common/Call%20of%20Duty%204/maps/mp/gametypes/_callbacksetup.gsx)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\maps\mp\ngx_admin\_menu.gsc](Z:/Steam/steamapps/common/Call%20of%20Duty%204/maps/mp/ngx_admin/_menu.gsc)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\ui_mp\scriptmenus\ngx_admin_mapmenu.menu](Z:/Steam/steamapps/common/Call%20of%20Duty%204/ui_mp/scriptmenus/ngx_admin_mapmenu.menu)
- Si la question est "ou est la verite du moteur/UI ?"
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\sources\CoD4x_Client_pub\src\ui_main.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Client_pub/src/ui_main.c)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\sources\CoD4x_Server\src\g_cmds.c](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/src/g_cmds.c)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\sources\CoD4x_Server\tools\cod4_dasm\src_backup\_ui_main_mp.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src_backup/_ui_main_mp.asm)
  - regarder [Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\sources\CoD4x_Server\tools\cod4_dasm\src_backup\_ui_shared.asm](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/_codex_map_sync/research/sources/CoD4x_Server/tools/cod4_dasm/src_backup/_ui_shared.asm)

## Etat de l'enquete sur `sr_votemap`

- Ce qu'on sait:
  - le shell UI est compile dans `mod.ff`
  - les clics transitent en `scriptMenuResponse` puis `menuresponse`
  - les hotkeys `openScriptMenu -1 ...` envoient aussi du `menuresponse`, sans menu publie pre-resolu
  - le client a une file d'attente `cg_waitingScriptMenu` pour les popup scriptmenus qui ne s'ouvrent pas tout de suite
  - le flow postgame vanilla passe deja par `endofgame`
  - le mod remplace `endofgame`, `scoreboard`, `quickmessage`
- Ce qui manque encore:
  - le handler SR exact qui remplit les entrees runtime du navigateur
  - l'instruction exacte qui ouvre `sr_votemap`
