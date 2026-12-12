#!/usr/bin/env bash
# The interface is written in English and translated in qml/i18n.js: no text
# left in another language, and none missing from a table.
set -euo pipefail

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
python3 -I - <<'PY'
import glob
import re
import sys

string = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
source = open("qml/i18n.js", encoding="utf-8").read()
tables = {}
for name, body in re.findall(r"^var (\w\w) = \{\n(.*?)^\}", source, re.S | re.M):
    entries = re.findall(r'^\s*"((?:[^"\\]|\\.)*)": "((?:[^"\\]|\\.)*)",?$', body, re.M)
    repeated = {key for key, _ in entries if [other for other, _ in entries].count(key) > 1}
    tables[name] = dict(entries)
    if repeated:
        sys.exit(f"i18n: repeated in the {name} table: {sorted(repeated)}")
if not tables:
    sys.exit("i18n: no tables found in qml/i18n.js")

# A text that is the translation of another: left behind, accents or not.
foreign = {value for table in tables.values() for value in table.values()} - {key for table in tables.values() for key in table}
problems, used = [], set()
for path in sorted(glob.glob("qml/*.qml") + glob.glob("qml/*.js")):
    if path.endswith("i18n.js"):
        continue
    text = open(path, encoding="utf-8").read()
    for number, line in enumerate(text.split("\n"), 1):
        code = re.sub(r"(^|\s)//.*$", "", line)
        for literal in string.findall(code):
            if re.search("[áéíóúüñÁÉÍÓÚÜÑ¿¡]", literal) or literal.strip() in foreign:
                problems.append(f'{path}:{number}: not in English: "{literal}"')
        for key in re.findall(r'\btr\(\s*"((?:[^"\\]|\\.)*)"', code):
            used.add(key)
            for name, table in tables.items():
                if key not in table:
                    problems.append(f'{path}:{number}: missing in the {name} table: "{key}"')
for name, table in tables.items():
    for key, value in table.items():
        if sorted(set(re.findall(r"%\d", key))) != sorted(set(re.findall(r"%\d", value))):
            problems.append(f'qml/i18n.js: {name}: the places of "{key}" and "{value}" differ')
    unused = sorted(set(table) - used)
    if unused:
        print(f"i18n: note: {len(unused)} unused in the {name} table: {unused}")
print("\n".join(problems))
sys.exit(1 if problems else 0)
PY
echo "Translation tests: PASS"
