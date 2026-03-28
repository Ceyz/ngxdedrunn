"""
Batch fix for GSC scripts: add isDefined() guards to prevent
'undefined is not an entity/field object' crashes.

Targets:
1. level.activ used as entity (method calls, property access) without guard
2. <var> delete() calls without isDefined guard

Safe approach: inline if-guard on same line, no structural changes.
"""

import re
import os
import glob
from pathlib import Path

MAPS_DIR = Path(r"Z:\Steam\steamapps\common\Call of Duty 4\Mods\ngx_deathrun\maps\mp")

# Stats
stats = {
    "files_scanned": 0,
    "files_modified": 0,
    "activ_guards_added": 0,
    "delete_guards_added": 0,
    "skipped_funcdef": 0,
    "skipped_already_guarded": 0,
}

def is_comment_line(line):
    """Check if line is a comment."""
    stripped = line.strip()
    return stripped.startswith("//") or stripped.startswith("/*") or stripped.startswith("*")

def is_function_def(line):
    """Check if line is a function definition (parameter list)."""
    stripped = line.strip()
    # Function defs look like: funcName( level.activ, ... )
    # They have a name followed by ( and end with ) possibly {
    # Key indicator: the line defines a function, not calls one
    # In GSC, function defs are: name(params)\n{
    # But also: name( level.activ )\n{
    # We detect by: starts with identifier( and level.activ is in parens as param
    if re.match(r'^[a-zA-Z_]\w*\s*\(', stripped):
        # Could be a function def OR a function call
        # Function defs don't have: self thread, level thread, self., etc. before them
        # And they're at column 0 or low indent
        # Best heuristic: if it's at indent 0 and has no "thread" or "self" or "[["
        indent = len(line) - len(line.lstrip())
        if indent == 0 and "thread" not in line and "self" not in line and "[[" not in line:
            return True
    return False

def line_already_guarded(line):
    """Check if the line already has an isDefined guard."""
    return "isDefined" in line

def prev_line_guards_activ(lines, idx):
    """Check if the previous meaningful line is an if(isDefined(level.activ)) that covers this line."""
    for i in range(idx - 1, max(idx - 3, -1), -1):
        stripped = lines[i].strip()
        if not stripped:
            continue
        if "isDefined" in stripped and "level.activ" in stripped:
            return True
        break
    return False

def fix_level_activ_line(line, lines, idx):
    """Add isDefined guard to a level.activ usage line. Returns (new_line, was_modified)."""

    if is_comment_line(line):
        return line, False

    if is_function_def(line):
        stats["skipped_funcdef"] += 1
        return line, False

    if line_already_guarded(line):
        stats["skipped_already_guarded"] += 1
        return line, False

    if prev_line_guards_activ(lines, idx):
        stats["skipped_already_guarded"] += 1
        return line, False

    stripped = line.strip()

    # Skip assignments TO level.activ (level.activ = something)
    # But NOT property assignments (level.activ.health = ...)
    if re.match(r'^level\.activ\s*=', stripped):
        return line, False

    # Skip lines where level.activ is only in a condition check
    if re.match(r'^(if|while|for)\s*\(', stripped) and 'level.activ' in stripped:
        # It's already in a condition context, skip
        return line, False

    # Skip notify/endon/waittill on level.activ (these are usually fine or needed)
    # Actually no, these also crash if level.activ is undefined

    # Detect: level.activ.<property> or level.activ <Method>()
    # These are the ones that crash
    has_property_access = re.search(r'level\.activ\.(?!ator)', stripped)  # .activ.something (not .activator)
    has_method_call = re.search(r'level\.activ\s+[a-zA-Z]', stripped)  # level.activ Method(
    has_as_arg = re.search(r'[,(]\s*level\.activ\s*[,)]', stripped)  # func(level.activ) - used as argument

    if not (has_property_access or has_method_call):
        # If it's just used as an argument, less likely to crash directly
        # but can still cause issues in the called function
        if has_as_arg:
            # Wrap these too - they'll pass undefined to functions
            pass
        else:
            return line, False

    # Get the indentation
    indent = line[:len(line) - len(line.lstrip())]

    # Wrap: if (isDefined(level.activ)) <original line trimmed>
    new_line = f"{indent}if (isDefined(level.activ)) {stripped}\n"

    stats["activ_guards_added"] += 1
    return new_line, True

def fix_delete_line(line):
    """Add isDefined guard to a delete() call. Returns (new_line, was_modified)."""

    if is_comment_line(line):
        return line, False

    if line_already_guarded(line):
        stats["skipped_already_guarded"] += 1
        return line, False

    stripped = line.strip()

    # Match patterns like: trigger delete(); varname delete(); level.something delete();
    m = re.match(r'^(\S+(?:\.\S+)*)\s+delete\s*\(\s*\)\s*;', stripped)
    if not m:
        return line, False

    var_name = m.group(1)
    indent = line[:len(line) - len(line.lstrip())]

    new_line = f"{indent}if (isDefined({var_name})) {stripped}\n"

    stats["delete_guards_added"] += 1
    return new_line, True


def process_file(filepath):
    """Process a single .gsc file."""
    stats["files_scanned"] += 1

    try:
        with open(filepath, 'r', encoding='utf-8', errors='replace') as f:
            lines = f.readlines()
    except Exception as e:
        print(f"  ERROR reading {filepath}: {e}")
        return

    modified = False
    new_lines = []

    for idx, line in enumerate(lines):
        new_line = line
        was_mod = False

        # Fix level.activ usage (skip level.activator, level.activKills, etc.)
        if re.search(r'level\.activ(?![\w])', line) and not is_comment_line(line):
            new_line, was_mod = fix_level_activ_line(line, lines, idx)

        # Fix delete() calls (only if not already modified above)
        if not was_mod and re.search(r'\bdelete\s*\(\s*\)', line) and not is_comment_line(line):
            new_line, was_mod = fix_delete_line(line)

        if was_mod:
            modified = True

        new_lines.append(new_line)

    if modified:
        stats["files_modified"] += 1
        with open(filepath, 'w', encoding='utf-8', newline='\n') as f:
            f.writelines(new_lines)
        print(f"  FIXED: {filepath.name}")


def main():
    print(f"Scanning {MAPS_DIR}...")
    print()

    gsc_files = sorted(MAPS_DIR.glob("*.gsc"))
    print(f"Found {len(gsc_files)} .gsc files")
    print()

    for filepath in gsc_files:
        process_file(filepath)

    print()
    print("=" * 50)
    print("RESULTS")
    print("=" * 50)
    print(f"Files scanned:          {stats['files_scanned']}")
    print(f"Files modified:         {stats['files_modified']}")
    print(f"level.activ guards:     {stats['activ_guards_added']}")
    print(f"delete() guards:        {stats['delete_guards_added']}")
    print(f"Skipped (func defs):    {stats['skipped_funcdef']}")
    print(f"Skipped (already safe): {stats['skipped_already_guarded']}")
    print()
    print("Total fixes applied:", stats['activ_guards_added'] + stats['delete_guards_added'])


if __name__ == "__main__":
    main()
