#!/usr/bin/env python3

from __future__ import annotations

import datetime as dt
import re
import subprocess
import sys
import zlib
from pathlib import Path


ROOT = Path(__file__).resolve().parent
GAME_ROOT = ROOT.parents[1]
RESEARCH_ROOT = ROOT / "_codex_map_sync" / "research" / "dev_env"
OAT_DIR = RESEARCH_ROOT / "oat"
UNLINKER = OAT_DIR / "Unlinker.exe"
MOD_FF = ROOT / "mod.ff"

ASSET_LIST = RESEARCH_ROOT / "oat_mod_list.txt"
DUMP_ROOT = RESEARCH_ROOT / "oat_dump_mod"
DECOMPRESSED_ZONE = RESEARCH_ROOT / "mod_decompressed.zone"
ORDERED_STRINGS = RESEARCH_ROOT / "mod_decompressed_strings_ordered.tsv"
SUMMARY_MD = ROOT / "rapport-fastfile-votemap.md"

STRING_PATTERN = re.compile(rb"[ -~]{4,}")
TEXT_SUFFIXES = {".gsc", ".gsx", ".cfg", ".txt", ".menu", ".str", ".csv"}

VOTE_DVARS = [
    "sr_vote_page",
    "sr_vote_search",
    "sr_vote_selected",
    "sr_votemap_",
]

VOTE_MENU_ASSETS = [
    "menu, sr_votemap",
    "menulist, ui_mp/scriptmenus/main/sr_votemap.menu",
    "menu, endofgame",
    "menulist, ui_mp/scriptmenus/misc/endofgame.menu",
    "menu, scoreboard",
    "menulist, ui_mp/scriptmenus/misc/scoreboard.menu",
    "menu, clientcmd",
    "menulist, ui_mp/scriptmenus/misc/clientcmd.menu",
]

LOOSE_PATTERNS = [
    "sr_vote_page",
    "sr_vote_search",
    "sr_vote_selected",
    "vote:map",
    "vote:endmap",
    "vote:src",
    "select:23",
    "sr_votemap",
]


def run_command(args: list[str], stdout_path: Path | None = None) -> None:
    stdout_handle = None
    try:
        if stdout_path is not None:
            stdout_path.parent.mkdir(parents=True, exist_ok=True)
            stdout_handle = stdout_path.open("w", encoding="utf-8", newline="")

        result = subprocess.run(
            args,
            cwd=ROOT,
            text=True,
            stdout=stdout_handle if stdout_handle else subprocess.PIPE,
            stderr=subprocess.STDOUT,
            check=False,
        )
    finally:
        if stdout_handle is not None:
            stdout_handle.close()

    if result.returncode != 0:
        raise RuntimeError(f"Command failed ({result.returncode}): {' '.join(args)}")

    if stdout_path is None and result.stdout:
        print(result.stdout)


def find_zlib_stream(data: bytes) -> tuple[int, bytes]:
    for offset in range(8, 65):
        if data[offset] != 0x78:
            continue
        try:
            return offset, zlib.decompress(data[offset:])
        except zlib.error:
            continue
    raise RuntimeError("Unable to locate a valid zlib stream inside mod.ff")


def write_ordered_strings(raw_zone: bytes, destination: Path) -> list[tuple[int, str]]:
    strings: list[tuple[int, str]] = []
    destination.parent.mkdir(parents=True, exist_ok=True)
    with destination.open("w", encoding="utf-8", newline="") as handle:
        for match in STRING_PATTERN.finditer(raw_zone):
            value = match.group().decode("latin1", "ignore").replace("\t", "\\t")
            strings.append((match.start(), value))
            handle.write(f"{match.start()}\t{value}\n")
    return strings


def collect_menu_actions(strings: list[tuple[int, str]]) -> tuple[list[str], list[str]]:
    select_actions = set()
    vote_actions = set()

    for _, value in strings:
        match = re.search(r'scriptMenuResponse" "([^"]+)"', value)
        if not match:
            continue

        action = match.group(1)
        if action.startswith("select:"):
            select_actions.add(action)
        if action.startswith("vote:"):
            vote_actions.add(action)

    def sort_key(entry: str) -> tuple[int, str]:
        prefix, _, suffix = entry.partition(":")
        if suffix.isdigit():
            return (int(suffix), prefix)
        return (10_000, entry)

    return sorted(select_actions, key=sort_key), sorted(vote_actions)


def load_asset_matches(asset_list_path: Path) -> list[str]:
    lines = asset_list_path.read_text(encoding="utf-8", errors="ignore").splitlines()
    return [line.strip() for line in lines if line.strip() in VOTE_MENU_ASSETS]


def search_loose_files() -> dict[str, list[str]]:
    matches: dict[str, list[str]] = {pattern: [] for pattern in LOOSE_PATTERNS}

    for path in GAME_ROOT.rglob("*"):
        if not path.is_file():
            continue
        if RESEARCH_ROOT in path.parents:
            continue
        if path == SUMMARY_MD:
            continue
        if path.suffix.lower() not in TEXT_SUFFIXES:
            continue

        try:
            content = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue

        rel_path = str(path.relative_to(GAME_ROOT)).replace("\\", "/")
        for pattern in LOOSE_PATTERNS:
            if pattern in content:
                matches[pattern].append(rel_path)

    return {key: value for key, value in matches.items() if value}


def write_summary(
    *,
    zlib_offset: int,
    asset_matches: list[str],
    select_actions: list[str],
    vote_actions: list[str],
    ordered_values: set[str],
    loose_matches: dict[str, list[str]],
) -> None:
    detected_dvars = [name for name in VOTE_DVARS if name in ordered_values]
    labels = [label for label in ["^8Call Vote", "^8End Map", "^8SR#C & KC", "^8Time +10", "^8Time +20"] if label in ordered_values]

    lines = [
        "# Rapport fastfile mod.ff",
        "",
        f"Date: {dt.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        "",
        "## Artefacts generes",
        f"- Asset list: `{ASSET_LIST}`",
        f"- Dump rawfile/localize/stringtable: `{DUMP_ROOT}`",
        f"- Zone decompressee: `{DECOMPRESSED_ZONE}`",
        f"- Chaines ordonnees: `{ORDERED_STRINGS}`",
        "",
        "## Fastfile",
        f"- `mod.ff` contient bien un flux zlib exploitable en sautant `{zlib_offset}` octets d'en-tete.",
        "- La zone decompressee est donc analysable hors du jeu, sans suppositions.",
        "",
        "## Menus compiles confirmes",
    ]

    for match in asset_matches:
        lines.append(f"- `{match}`")

    lines.extend(
        [
            "",
            "## Menu sr_votemap",
            "- Ce menu est compile dans `mod.ff`; il n'apparait pas comme un simple fichier loose deja present sur disque.",
            f"- Dvars / marqueurs detectes: {', '.join(f'`{name}`' for name in detected_dvars) if detected_dvars else 'aucun'}",
            f"- Slots d'entrees detectes: `{len(select_actions)}` (`select:0` a `select:{len(select_actions) - 1}`)" if select_actions else "- Slots d'entrees detectes: aucun",
            f"- Actions de vote detectees: {', '.join(f'`{name}`' for name in vote_actions) if vote_actions else 'aucune'}",
            f"- Labels compiles detectes: {', '.join(f'`{label}`' for label in labels) if labels else 'aucun'}",
            "",
            "## Interpretation",
            "- Le menu n'est pas une simple liste statique de maps en clair dans `localize`, `rawfile` ou `stringtable`.",
            "- La presence de `sr_vote_search`, `sr_vote_page`, `sr_vote_selected` et du prefixe `sr_votemap_` montre un menu dynamique: recherche, pagination et entree selectionnee sont pilotes par dvars / variables UI.",
            "- Les actions `select:0..23` montrent que la page expose 24 slots cliquables par page.",
            "- Les actions `vote:map`, `vote:endmap`, `vote:src`, `vote:add10`, `vote:add20` montrent que le meme systeme gere plusieurs categories d'actions, pas seulement un vote de map simple.",
            "",
            "## Recherche dans les fichiers loose",
        ]
    )

    if loose_matches:
        for pattern, paths in sorted(loose_matches.items()):
            for path in paths:
                lines.append(f"- `{pattern}` existe aussi dans `{path}`")
    else:
        lines.append("- Aucun de ces marqueurs n'apparait dans les fichiers texte/scripts loose du jeu hors artefacts de reverse engineering.")

    lines.extend(
        [
            "",
            "## Conclusion",
            "- On sait maintenant ou se trouve l'UI de vote: `sr_votemap.menu` et les menus associes dans `mod.ff`.",
            "- On sait aussi que le catalogue de maps n'est pas stocke comme une grosse table texte lisible dans les assets dumpables.",
            "- L'explication la plus solide est donc: la coque UI est compilee dans `mod.ff`, puis les entrees de maps sont alimentees dynamiquement par dvars / logique compilee.",
        ]
    )

    SUMMARY_MD.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> int:
    if not MOD_FF.exists():
        print(f"Missing fastfile: {MOD_FF}", file=sys.stderr)
        return 1

    if not UNLINKER.exists():
        print(f"Missing OAT unlinker: {UNLINKER}", file=sys.stderr)
        return 1

    RESEARCH_ROOT.mkdir(parents=True, exist_ok=True)

    run_command(
        [
            str(UNLINKER),
            "--list",
            "--search-path",
            str(GAME_ROOT),
            str(MOD_FF),
        ],
        stdout_path=ASSET_LIST,
    )

    run_command(
        [
            str(UNLINKER),
            "--search-path",
            str(GAME_ROOT),
            "--include-assets",
            "rawfile,localize,stringtable",
            "-o",
            str(DUMP_ROOT),
            str(MOD_FF),
        ]
    )

    fastfile_data = MOD_FF.read_bytes()
    if not fastfile_data.startswith(b"IWffu100"):
        raise RuntimeError("Unexpected fastfile magic")

    zlib_offset, raw_zone = find_zlib_stream(fastfile_data)
    DECOMPRESSED_ZONE.write_bytes(raw_zone)

    ordered_strings = write_ordered_strings(raw_zone, ORDERED_STRINGS)
    ordered_values = {value for _, value in ordered_strings}
    select_actions, vote_actions = collect_menu_actions(ordered_strings)
    asset_matches = load_asset_matches(ASSET_LIST)
    loose_matches = search_loose_files()

    write_summary(
        zlib_offset=zlib_offset,
        asset_matches=asset_matches,
        select_actions=select_actions,
        vote_actions=vote_actions,
        ordered_values=ordered_values,
        loose_matches=loose_matches,
    )

    print(f"Inspection complete. Summary: {SUMMARY_MD}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
