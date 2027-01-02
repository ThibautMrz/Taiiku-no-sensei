"""Every row and every link of the old database must be in the new one.
Usage: compare.py <old store> <new store>"""
import re, sqlite3, sys
from collections import Counter

def name(text):  # Core Data numbers its tables: a new model moves the numbers.
    return re.sub(r"(?<=_)\d+|^Z_?\d+(?=[A-Z_])", "#", text)

def tables(path):
    base = sqlite3.connect(path)
    found = {}
    for (table,) in base.execute("select name from sqlite_master where type='table' and name like 'Z%'").fetchall():
        if table in ("Z_METADATA", "Z_MODELCACHE", "Z_PRIMARYKEY"): continue
        columns = [row[1] for row in base.execute(f'pragma table_info("{table}")')]
        found[name(table)] = [name(c) for c in columns], base.execute(f'select * from "{table}"').fetchall()
    return found

old, new = tables(sys.argv[1]), tables(sys.argv[2])
bad = total = 0
for table, (columns, rows) in sorted(old.items()):
    if table not in new: print("MISSING TABLE", table); bad += 1; continue
    after, later = new[table]
    lost = [c for c in columns if c not in after]
    keep = [c for c in columns if c in after and c not in ("Z_ENT", "Z_OPT")]
    pick = lambda cols, data: Counter(tuple(r[cols.index(c)] for c in keep) for r in data)
    gone, added = pick(columns, rows) - pick(after, later), pick(after, later) - pick(columns, rows)
    total += len(rows)
    ok = not gone and not added and not lost
    bad += not ok
    print(f"{'ok ' if ok else 'BAD'} {table}: {len(rows)} -> {len(later)} rows", lost or "", list(gone)[:2] if gone else "", list(added)[:2] if added else "")
print("new tables:", [t for t in new if t not in old])
print(f"{total} rows compared, {bad} tables differ")
sys.exit(bool(bad) or total == 0)
