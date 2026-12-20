#!/usr/bin/env python3
"""Cheap scope check for the GDScript of this project.

There is no Godot binary in the sandbox, so a parser alone is not enough:
gdtoolkit happily accepts `G.GRID` or a constant that was renamed in one
place only, and the editor then refuses to run. This script catches the two
mistakes that actually happened:

  * a CONSTANT or enum member used but never declared in the file;
  * a private function called but never written (`_cycle_door()` and nothing
    else).

It is deliberately dumb - strings and comments are stripped first, engine
globals are listed below, everything else has to be declared in the file.

    python3 tools/gd_scope.py SCRIPTS/HUD/level_editor.gd ...

Exit code 0 = nothing suspicious, 1 = the lines printed are worth a look.
"""
import re
import sys

# Engine constants and singletons that are never declared in a script.
ENGINE = set("""
PI TAU INF NAN OK FAILED ERR_FILE_NOT_FOUND
KEY_ENTER KEY_KP_ENTER KEY_ESCAPE KEY_SPACE
JSON Engine OS Time Input DisplayServer ProjectSettings DirAccess FileAccess
""".split())


def strip_noise(text):
    """Drop comments and string literals, keep the code."""
    out = []
    index = 0
    length = len(text)
    while index < length:
        char = text[index]
        if char == "#":
            while index < length and text[index] != "\n":
                index += 1
        elif char in "\"'":
            quote = char
            index += 1
            while index < length and text[index] != quote:
                if text[index] == "\\":
                    index += 1
                index += 1
            index += 1
            out.append(" ")
        else:
            out.append(char)
            index += 1
    return "".join(out)


def declared_names(body):
    names = set(re.findall(r"(?:const|var)\s+(\w+)", body))
    for enum_body in re.findall(r"enum\s+\w+\s*\{([^}]*)\}", body):
        for part in enum_body.split(","):
            name = part.split("=")[0].strip()
            if name:
                names.add(name)
    for params in re.findall(r"func\s+\w+\s*\(([^)]*)\)", body):
        names |= set(re.findall(r"(\w+)\s*:", params))
    for params in re.findall(r"signal\s+\w+\(([^)]*)\)", body):
        names |= set(re.findall(r"(\w+)\s*:", params))
    names |= set(re.findall(r"\bfor\s+(\w+)\s+in\b", body))
    names |= set(re.findall(r"\bmatch\s+(\w+)", body))
    return names


def check(path):
    body = strip_noise(open(path, encoding="utf-8").read())
    names = declared_names(body)
    funcs = set(re.findall(r"func\s+(\w+)", body))
    problems = []
    for name in sorted(set(re.findall(r"(?<![\.\w])([A-Z][A-Z0-9_]{2,})\b", body))):
        if name in ENGINE or name in names:
            continue
        problems.append(f"{path}: constant or enum {name} is not declared")
    for name in sorted(set(re.findall(r"(?<![\.\w])(_\w+)\s*\(", body))):
        if name not in funcs:
            problems.append(f"{path}: function {name}() is not written here")
    return problems


def main(argv):
    if not argv:
        print(__doc__)
        return 1
    problems = []
    for path in argv:
        problems.extend(check(path))
    for line in problems:
        print(line)
    if not problems:
        print("scope check: clean")
    return 0 if not problems else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
