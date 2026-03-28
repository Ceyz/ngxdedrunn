# Rapport fastfile mod.ff

Date: 2026-03-17 06:40:07

## Artefacts generes
- Asset list: `Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\dev_env\oat_mod_list.txt`
- Dump rawfile/localize/stringtable: `Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\dev_env\oat_dump_mod`
- Zone decompressee: `Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\dev_env\mod_decompressed.zone`
- Chaines ordonnees: `Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\_codex_map_sync\research\dev_env\mod_decompressed_strings_ordered.tsv`

## Fastfile
- `mod.ff` contient bien un flux zlib exploitable en sautant `12` octets d'en-tete.
- La zone decompressee est donc analysable hors du jeu, sans suppositions.

## Menus compiles confirmes
- `menu, sr_votemap`
- `menulist, ui_mp/scriptmenus/main/sr_votemap.menu`
- `menu, clientcmd`
- `menulist, ui_mp/scriptmenus/misc/clientcmd.menu`
- `menu, endofgame`
- `menulist, ui_mp/scriptmenus/misc/endofgame.menu`
- `menu, scoreboard`
- `menulist, ui_mp/scriptmenus/misc/scoreboard.menu`

## Menu sr_votemap
- Ce menu est compile dans `mod.ff`; il n'apparait pas comme un simple fichier loose deja present sur disque.
- Dvars / marqueurs detectes: `sr_vote_page`, `sr_vote_search`, `sr_vote_selected`, `sr_votemap_`
- Slots d'entrees detectes: `24` (`select:0` a `select:23`)
- Actions de vote detectees: `vote:add10`, `vote:add20`, `vote:endmap`, `vote:map`, `vote:src`
- Labels compiles detectes: `^8Call Vote`, `^8End Map`, `^8SR#C & KC`, `^8Time +10`, `^8Time +20`

## Interpretation
- Le menu n'est pas une simple liste statique de maps en clair dans `localize`, `rawfile` ou `stringtable`.
- La presence de `sr_vote_search`, `sr_vote_page`, `sr_vote_selected` et du prefixe `sr_votemap_` montre un menu dynamique: recherche, pagination et entree selectionnee sont pilotes par dvars / variables UI.
- Les actions `select:0..23` montrent que la page expose 24 slots cliquables par page.
- Les actions `vote:map`, `vote:endmap`, `vote:src`, `vote:add10`, `vote:add20` montrent que le meme systeme gere plusieurs categories d'actions, pas seulement un vote de map simple.
- Le dump ordonne montre aussi des groupes UI distincts:
  - `votemap`
  - `entry`
  - `call`
- Cela renforce l'idee d'un navigateur de maps pagine avec une zone de selection et une zone d'actions.

## Lien avec `callvote`

- `callvote` n'apparait pas comme asset `menu` dans `mod.ff`.
- Pourtant, le serveur publie bien `callvote` comme menu actif via configstring `1970`.
- Une comparaison avec le fastfile vanilla `common_mp.ff` montre que:
  - `callvote`, `changemap`, `changegametype` et `kickplayer` appartiennent au flow vanilla
  - le vote de map vanilla passe par `uiScript "voteMap"`
  - il existe aussi un asset vanilla `ui_mp/scriptmenus/votemap.menu`
- A l'inverse, `sr_votemap` existe dans `mod.ff` mais n'apparait pas comme menu actif publie par le serveur.
- L'interpretation la plus solide a ce stade est donc plus precise:
  - `sr_votemap` ressemble davantage a un equivalent custom de `votemap.menu`
  - il ne ressemble pas a un remplacement direct du `callvote.menu` racine
  - le remplissage des maps reste dynamique et probablement pilote par variables UI / logique compilee

## Recherche dans les fichiers loose
- Aucun de ces marqueurs n'apparait dans les fichiers texte/scripts loose du jeu hors artefacts de reverse engineering.

## Conclusion
- On sait maintenant ou se trouve l'UI de vote: `sr_votemap.menu` et les menus associes dans `mod.ff`.
- On sait aussi que le catalogue de maps n'est pas stocke comme une grosse table texte lisible dans les assets dumpables.
- L'explication la plus solide est donc: la coque UI est compilee dans `mod.ff`, puis les entrees de maps sont alimentees dynamiquement par dvars / logique compilee.
