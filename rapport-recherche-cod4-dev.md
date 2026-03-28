# Rapport de recherche CoD4 / CoD4x

Date: 2026-03-17

## But

Ce rapport resume ce que j'ai appris en allant chercher des sources de reference CoD4 / CoD4x pour mieux developer le serveur, les menus admin, le workflow de test et l'integration des maps.

## Sources web utilisees

- CoD4x Server wiki, Getting Started:
  - [https://github.com/callofduty4x/CoD4x_Server/wiki/Getting-Started](https://github.com/callofduty4x/CoD4x_Server/wiki/Getting-Started)
- CoD4x docs, script locations:
  - [https://github.com/callofduty4x/cod4x-docs/blob/master/modding/scriptingguide/script-locations.md](https://github.com/callofduty4x/cod4x-docs/blob/master/modding/scriptingguide/script-locations.md)
- CoD4x docs, overriding scripts:
  - [https://github.com/callofduty4x/cod4x-docs/blob/master/modding/scriptingguide/overriding-scripts.md](https://github.com/callofduty4x/cod4x-docs/blob/master/modding/scriptingguide/overriding-scripts.md)
- CoD4x docs, server configuration:
  - [https://github.com/callofduty4x/cod4x-docs/blob/master/server-configuration.md](https://github.com/callofduty4x/cod4x-docs/blob/master/server-configuration.md)
- Bot Warfare README:
  - [https://github.com/ineedbots/iw3_bot_warfare](https://github.com/ineedbots/iw3_bot_warfare)
- Bot Warfare callback bootstrap:
  - [https://github.com/ineedbots/iw3_bot_warfare/blob/master/maps/mp/gametypes/_callbacksetup.gsx](https://github.com/ineedbots/iw3_bot_warfare/blob/master/maps/mp/gametypes/_callbacksetup.gsx)
- Bot Warfare menu controller:
  - [https://github.com/ineedbots/iw3_bot_warfare/blob/master/maps/mp/bots/_menu.gsc](https://github.com/ineedbots/iw3_bot_warfare/blob/master/maps/mp/bots/_menu.gsc)
- ZoneTool repository, utile pour les fastfiles IW3 a l'avenir:
  - [https://github.com/ZoneTool/zonetool](https://github.com/ZoneTool/zonetool)
- OpenAssetTools repository, utile pour lister et dumper certains assets IW3:
  - [https://github.com/Laupetin/OpenAssetTools](https://github.com/Laupetin/OpenAssetTools)

## Ce que j'ai appris

### 1. Le meilleur workflow de test local est un vrai serveur dedie local

- Le wiki CoD4x recommande explicitement un serveur local dedie et meme un bind local `127.0.0.1` pour les tests.
- Le pattern de test local a retenir est:
  - lancer un serveur dedie en local
  - se connecter depuis le client avec `connect 127.0.0.1`
- Implication concrete pour ce projet:
  - il faut un script de test local reproductible
  - il faut privilegier `cod4x18_dedrun.exe` si le binaire dedie est disponible
  - sinon, fallback sur `iw3mp.exe` reste acceptable pour preparer le terrain

### 2. Le chargement des scripts CoD4x repose sur les emplacements et overrides, pas seulement sur le fastfile

- Les docs CoD4x sur les emplacements et l'override montrent qu'on peut injecter des scripts loose dans les bons dossiers pour etendre le comportement du serveur.
- En pratique, pour ce mod, le point d'ancrage cle est:
  - [\_callbacksetup.gsx](Z:/Steam/steamapps/common/Call%20of%20Duty%204/maps/mp/gametypes/_callbacksetup.gsx)
- Implication concrete:
  - continuer a brancher le menu admin et les comportements serveur via les callbacks est la bonne direction
  - on n'a pas besoin d'editer le fastfile du mod pour chaque ajout de logique serveur

### 3. Un vrai menu ingame propre repose sur le duo GSC + scriptmenu

- Bot Warfare prouve qu'un vrai menu admin peut etre pilote proprement en script.
- Les mecanismes confirmes pour CoD4 sont:
  - `openMenu(...)`
  - `waittill("menuresponse", ...)`
  - `scriptMenuResponse` dans les fichiers `.menu`
- Implication concrete:
  - la bonne architecture n'est pas un HUD-only hack
  - il faut un fichier `.menu` genere proprement pour le clic souris
  - il faut un controleur GSC qui ouvre les pages, recoit les reponses et applique les actions admin

### 4. Un menu admin robuste doit etre pense comme un systeme d'autorisations, pas juste un browser de maps

- Bot Warfare montre une logique simple et robuste:
  - bootstrap en callback
  - controle d'acces par GUID / host
  - menu decouple de la rotation standard
- Implication concrete:
  - `ngx_admin.cfg` avec GUIDs est la bonne base
  - le premier host peut rester un mode pratique en local
  - sur Internet, la bonne pratique reste la whitelist GUID

### 5. La rotation ne doit pas etre aleatoire si on veut vraiment integrer toutes les maps

- Le mod compile probablement son vote de fin de manche, donc il ne faut pas compter sur un patch simple de la logique de vote.
- En revanche, le serveur controle ce qu'il met dans `sv_mapRotation`.
- Implication concrete:
  - une rotation "chunked" est meilleure qu'un random pur
  - a chaque lancement, le serveur peut exposer une tranche suivante de maps
  - ca augmente les chances que les maps apparaissent dans les mecanismes qui lisent la rotation
  - en parallele, le menu admin ingame permet de charger n'importe quelle map installee hors rotation

### 6. Le fastfile du mod est maintenant partiellement cartographie

- Avec `OpenAssetTools`, j'ai pu lister les assets de `mod.ff` et confirmer noir sur blanc:
  - `menu, sr_votemap`
  - `menulist, ui_mp/scriptmenus/main/sr_votemap.menu`
  - `menu, endofgame`
  - `menu, scoreboard`
  - `menu, clientcmd`
- En decomprimant `mod.ff`, j'ai aussi recupere les chaines UI du bloc de vote:
  - `sr_vote_page`
  - `sr_vote_search`
  - `sr_vote_selected`
  - `sr_votemap_`
  - `select:0` a `select:23`
  - `vote:map`
  - `vote:endmap`
  - `vote:src`
  - `vote:add10`
  - `vote:add20`
- Implication concrete:
  - le systeme de vote/maps existe bien dans `mod.ff`
  - ce n'est pas juste une petite liste hardcodee de trois maps
  - le menu est structure comme une UI dynamique avec recherche, pagination et `24` entrees par page

### 7. Le catalogue de maps n'est pas stocke comme une simple grosse table texte

- J'ai dumpe tout ce que `OpenAssetTools` sait extraire pour IW3 sur ce mod:
  - `rawfile`
  - `localize`
  - `stringtable`
- Dans ces assets dumpables:
  - je retrouve l'UI de vote et ses dvars
  - je retrouve seulement `3` references `mp_dr_*` directement lisibles, toutes dans des fichiers `vision/...`
  - je ne retrouve pas une grande table texte contenant toutes les maps du serveur
- Implication concrete:
  - les noms de maps affiches dans `sr_votemap` sont tres probablement injectes dynamiquement a l'execution
  - la logique qui remplit les slots du menu est donc vraisemblablement compilee ou alimentee par des dvars / structures internes

### 8. Il me faut un outillage reproductible, pas juste une analyse ponctuelle

- J'ai ajoute [inspect-mod-fastfile.py](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/inspect-mod-fastfile.py) pour regrouper l'inspection:
  - listing des assets `mod.ff`
  - dump des `rawfile` / `localize` / `stringtable`
  - decompression du fastfile
  - extraction des chaines ordonnees
  - generation de [rapport-fastfile-votemap.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/rapport-fastfile-votemap.md)
- Implication concrete:
  - on peut refaire l'analyse rapidement apres chaque changement
  - on a maintenant un vrai mini environnement de reverse engineering local pour continuer proprement

## Consequences concretes pour ce projet

- Continuer a investir dans les scripts loose et menus `.menu` est rentable.
- Il faut garder deux chemins de changement de map:
  - la rotation serveur
  - le menu admin ingame
- Il faut traiter `sr_votemap` comme une UI compilee dynamique, pas comme un simple fichier texte manquant.
- Il faut un vrai mode "dev test local" separant:
  - generation de cfg
  - lancement serveur local
  - lancement client local
  - collecte de logs
- Il faut garder un journal de recherche vivant dans [memory.md](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/memory.md), un rapport de bonnes pratiques comme celui-ci, et un rapport fastfile plus forensique.

## Ce que je considere maintenant comme bonnes pratiques pour ce repo

- Menus admin:
  - generer les `.menu` depuis le catalogue local de maps
  - garder le controleur GSC simple et stable
- Vote / maps:
  - distinguer la coque UI compilee (`sr_votemap`) de la source reelle des noms de maps
  - chercher ensuite le producteur des dvars / entrees de vote plutot qu'une hypothese de gros tableau texte
- Rotation:
  - preferer une rotation par tranches persistantes
  - garder une liste complete exportee a part
- Tests:
  - disposer d'un script de test local serveur + client
  - activer les logs utiles en mode test
- Recherche:
  - traiter `mod.ff` comme un bloc compile a analyser avec de vrais outils IW3 si on veut aller plus loin que la simple integration serveur

## Prochaines pistes de haut niveau

- Verifier en jeu si le scriptmenu genere est bien charge par le client avec le mod.
- Remonter maintenant du menu `sr_votemap` vers la logique qui remplit `sr_vote_page`, `sr_vote_selected` et les slots `select:*`.
- Capturer les GUIDs des admins reels et verrouiller `ngx_admin.cfg`.
- Tester si la UI de vote de fin de manche lit effectivement la rotation exposee par le serveur.
- Evaluer ZoneTool ou une extension custom pour aller plus loin que la simple extraction de chaines et de noms d'assets.
