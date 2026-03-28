# NGX Deathrun server

## Ce que fait ce dossier

- `telecharger-toutes-les-maps.bat` synchronise les addons BraXi Deathrun dans `Call of Duty 4\usermaps`.
- `detect-fastdl-url.ps1` affiche l'URL FastDL conseillee a partir de ton IP publique et de ton IP locale.
- `lancer-serveur-internet.bat` demarre le FastDL HTTP puis le serveur dedie CoD4, et affiche les commandes `/connect` Internet et LAN a partager.
- `lancer-serveur-lan.bat` demarre un serveur local sans FastDL.
- `lancer-client-local.bat` lance un client local avec `net_port 28960` pour jouer sur la meme machine que le serveur.
- `lancer-admin-ui.bat` ouvre une UI admin locale pour charger n'importe quelle map installee via RCON.
- `lancer-test-local.bat` prepare un test local, lance un serveur local et peut lancer le client pour tester.
- `arreter-test-local.bat` arrete les processus du test local precedent.
- `ouvrir-ports-firewall.ps1` ajoute les regles Windows Firewall pour le jeu et le HTTP.
- `ngx_admin.cfg` garde la config persistante du menu admin ingame.
- `memory.md` garde les notes d'enquete sur le mod et le systeme de maps.
- `rapport-recherche-cod4-dev.md` resume les bonnes pratiques CoD4 / CoD4x apprises depuis les sources web.
- `rapport-fastfile-votemap.md` resume ce que le reverse engineering du `mod.ff` a prouve sur le systeme de vote/maps.
- `inspect-mod-fastfile.py` regenere les artefacts de reverse engineering du `mod.ff` et le rapport fastfile.

## Pour heberger sur Internet

1. Lance `telecharger-toutes-les-maps.bat`.
2. Lance `ouvrir-ports-firewall.ps1` en admin si besoin.
3. Ouvre aussi sur ton routeur :
   - UDP `28961` vers ton PC
   - TCP `8000` vers ton PC
4. Tu peux verifier l'URL conseillee avec `detect-fastdl-url.ps1`.
5. Lance `lancer-serveur-internet.bat`.
6. Le script affichera directement :
   - `/connect TON_IP_PUBLIQUE:28961`
   - `/connect TON_IP_LOCALE:28961`
7. Donne a tes amis :
   - la connexion jeu : `connect TON_IP_PUBLIQUE:28961`
   - si besoin, ils doivent avoir `cl_allowDownload 1` et `cl_wwwDownload 1`

Note :
- `lancer-serveur-internet.bat` utilise `28961` par defaut pour laisser `28960` libre a ton client Steam
- depuis le meme PC que le serveur, teste plutot `connect TON_IP_LOCALE:28961`
- beaucoup de routeurs ne gerent pas bien le loopback/NAT hairpin sur l'IP publique
- si tu joues sur la meme machine que le serveur, utilise plutot `lancer-client-local.bat`
- si ta Freebox impose des ports publics > `32768`, garde le serveur local en `28961` mais redirige par exemple :
  - UDP/TCP `40061` -> `28961` pour le jeu
  - TCP `40080` -> `8000` pour le FastDL
  - dans ce cas, les amis utilisent `/connect TON_IP_PUBLIQUE:40061`

## UI admin locale

1. Lance le serveur d'abord.
2. Lance `lancer-admin-ui.bat`.
3. L'UI s'ouvre sur `http://127.0.0.1:8765/`.
4. Clique sur une map pour envoyer `map <nom>` au serveur par RCON.

Notes :
- Cette UI liste toutes les maps valides presentes dans `usermaps`, pas seulement les 20 maps de la rotation du lancement.
- Si tu changes le mot de passe RCON au demarrage du serveur, entre le meme dans `lancer-admin-ui.bat`.

## Menu admin ingame

Le menu admin ingame est maintenant base sur un vrai `scriptmenu` pagine, avec un ecran `Admin Home` puis un navigateur de maps.

Controles par defaut :
- ouvrir : `grenade frag + grenade speciale`
- naviguer : souris / clic dans le menu
- fermer : bouton `Close` ou `ECHAP`

Fichiers generes :
- `ui_mp\scriptmenus\ngx_admin_mapmenu.menu`
- `scripts\mp\ngx_admin_generated.gsc`

Fonctions actuelles :
- `Browse All Maps`
- `Restart Current Map`
- retour `Admin Home` depuis les pages de maps

Config persistante :
- edite `ngx_admin.cfg`
- `set ngx_admin_menu "1"` active le menu
- `set ngx_admin_first_is_host "1"` donne le menu au premier joueur connecte
- `set ngx_admin_guids ""` permet d'ajouter plusieurs admins par GUID separes par des virgules

Important pour un serveur Internet public :
- mets `ngx_admin_first_is_host` a `0`
- utilise plutot `ngx_admin_guids`
- le script ecrit les GUID des joueurs dans la console serveur quand ils se connectent

## Rotation des maps

- Le serveur n'utilise plus un random pur par defaut.
- Il privilegie maintenant les maps validees:
  - [validated_maps.txt](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/validated_maps.txt) contient les maps confirmees comme stables au boot
  - la rotation et le menu admin ingame utilisent cette liste quand elle existe
  - les autres maps restent telechargees sur disque pour le FastDL, mais ne sont pas exposees en live tant qu'elles n'ont pas ete validees
- La validation se fait avec:

```powershell
powershell -ExecutionPolicy Bypass -File .\validate-server-maps.ps1 -OnlyUnknown
```

- Une fois suffisamment de maps validees, le serveur utilise une rotation `Chunked`:
  - une tranche de `20` maps validees est exposee a chaque lancement
  - le lancement suivant prend la tranche suivante
  - au fil des relances, tout le catalogue valide passe dans la rotation
- Fichiers utiles :
  - `server_rotation.txt` : tranche active du lancement
  - `server_rotation_all.txt` : catalogue complet actuellement jouable par le serveur
  - `rotation_cursor.txt` : curseur persistant pour la prochaine tranche

Ca n'empeche pas d'avoir toutes les maps deja telechargees chez toi pour le FastDL.

## Test local dev

1. Lance `lancer-test-local.bat`.
2. Le script regenere la config serveur de test local.
3. Il lance un serveur local sur `127.0.0.1`.
4. Il peut aussi lancer le client automatiquement pour tester le mod localement.
5. Quand tu as fini, lance `arreter-test-local.bat`.

Notes :
- Si `cod4x18_dedrun.exe` est un jour present dans le dossier du jeu, le script le preferera automatiquement.
- Sinon il utilise `iw3mp.exe`.
- Le `DryRun` et la preparation du test local n'avancent plus le curseur de rotation.

## Reverse engineering du mod

- `inspect-mod-fastfile.py` automatise l'inspection du `mod.ff`.
- Il s'appuie sur `OpenAssetTools` installe dans `_codex_map_sync\\research\\dev_env\\oat`.
- Il regenere:
  - `oat_mod_list.txt`
  - `oat_dump_mod`
  - `mod_decompressed.zone`
  - `mod_decompressed_strings_ordered.tsv`
  - `rapport-fastfile-votemap.md`

Usage:

```powershell
python .\inspect-mod-fastfile.py
```

## Notes utiles

- Le FastDL sert directement la racine du jeu sur ton PC, donc les fichiers dans `Mods\ngx_deathrun` et `usermaps\...` sont telecharges par HTTP depuis ta machine.
- Les sites web utilises pour recuperer les maps ne sont pas utilises par tes amis pendant la partie. Une fois les maps telechargees chez toi, c'est ton FastDL local qui sert les fichiers.
- Le `.bat` principal [lancer-serveur-internet.bat](Z:/Steam/steamapps/common/Call%20of%20Duty%204/Mods/ngx_deathrun/lancer-serveur-internet.bat) est maintenant non interactif:
  - il detecte l'URL FastDL
  - il lance le FastDL local
  - il lance le dedie
  - il affiche directement les `/connect`
  - il attend maintenant que le serveur reponde vraiment avant de considerer le demarrage comme pret
- Le script serveur exporte maintenant aussi un catalogue complet jouable et fait tourner les maps par tranches persistantes pour eviter de depasser la longueur de rotation de CoD4.
- Le reverse engineering a maintenant prouve que le vote de maps est pilote par le menu compile `sr_votemap.menu` dans `mod.ff`, avec recherche, pagination et `24` slots cliquables par page.
- En revanche, je ne trouve toujours pas de grosse table texte lisible contenant toutes les maps telechargees dans les assets dumpables du mod; en pratique, le menu admin ingame ou l'UI admin locale restent les moyens les plus fiables de charger une map precise.
- Si tu veux forcer une map precise depuis la console serveur :

```cfg
map mp_dr_trench
```

- La rotation utilise uniquement les maps qui ont bien leur `.ff`.
- Une map incomplete deja detectee chez toi : `mp_deathrun_bricky`.
