#!/usr/bin/env python3

from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parent
DEFAULT_TSV = ROOT / "_codex_map_sync" / "research" / "dev_env" / "mod_decompressed_strings_ordered.tsv"


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Search ordered fastfile strings with line/offset context."
    )
    parser.add_argument(
        "patterns",
        nargs="+",
        help="Pattern(s) to search. Fixed-string by default; use --regex for regex mode.",
    )
    parser.add_argument(
        "--path",
        type=Path,
        default=DEFAULT_TSV,
        help=f"Ordered TSV to search. Defaults to {DEFAULT_TSV}",
    )
    parser.add_argument(
        "--context",
        type=int,
        default=3,
        help="Number of lines of context before/after each hit. Default: 3",
    )
    parser.add_argument(
        "--ignore-case",
        action="store_true",
        help="Case-insensitive matching.",
    )
    parser.add_argument(
        "--regex",
        action="store_true",
        help="Treat patterns as regular expressions instead of fixed strings.",
    )
    return parser.parse_args()


def load_records(path: Path) -> list[tuple[int, int, str]]:
    records: list[tuple[int, int, str]] = []
    with path.open("r", encoding="utf-8", errors="replace") as handle:
        for line_number, line in enumerate(handle, start=1):
            line = line.rstrip("\r\n")
            if not line:
                continue
            try:
                offset_text, value = line.split("\t", 1)
            except ValueError:
                continue
            try:
                offset = int(offset_text)
            except ValueError:
                continue
            records.append((line_number, offset, value))
    return records


def compile_matchers(patterns: list[str], *, regex: bool, ignore_case: bool) -> list[tuple[str, re.Pattern[str] | None]]:
    flags = re.IGNORECASE if ignore_case else 0
    matchers: list[tuple[str, re.Pattern[str] | None]] = []
    for pattern in patterns:
        compiled = re.compile(pattern, flags) if regex else None
        matchers.append((pattern, compiled))
    return matchers


def matches(value: str, pattern: str, compiled: re.Pattern[str] | None, *, ignore_case: bool) -> bool:
    if compiled is not None:
        return compiled.search(value) is not None
    if ignore_case:
        return pattern.lower() in value.lower()
    return pattern in value


def format_record(record: tuple[int, int, str]) -> str:
    line_number, offset, value = record
    return f"{line_number:>7} [{offset:>9}] {value}"


def main() -> int:
    args = parse_args()
    if not args.path.exists():
        print(f"Missing TSV: {args.path}", file=sys.stderr)
        return 1

    records = load_records(args.path)
    if not records:
        print(f"No records loaded from: {args.path}", file=sys.stderr)
        return 1

    matchers = compile_matchers(args.patterns, regex=args.regex, ignore_case=args.ignore_case)

    print(f"# Searching {args.path}")
    print()

    any_hit = False
    for pattern, compiled in matchers:
        hits = [index for index, (_, _, value) in enumerate(records) if matches(value, pattern, compiled, ignore_case=args.ignore_case)]
        print(f"## Pattern: {pattern}")
        if not hits:
            print("(no matches)")
            print()
            continue

        any_hit = True
        rendered_ranges: list[tuple[int, int]] = []
        for hit in hits:
            start = max(0, hit - args.context)
            end = min(len(records) - 1, hit + args.context)
            if rendered_ranges and start <= rendered_ranges[-1][1] + 1:
                rendered_ranges[-1] = (rendered_ranges[-1][0], max(rendered_ranges[-1][1], end))
            else:
                rendered_ranges.append((start, end))

        for start, end in rendered_ranges:
            print("---")
            for idx in range(start, end + 1):
                prefix = ">" if idx in hits else " "
                print(f"{prefix} {format_record(records[idx])}")
        print()

    return 0 if any_hit else 2


if __name__ == "__main__":
    raise SystemExit(main())
