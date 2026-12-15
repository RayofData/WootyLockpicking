"""Validate the CSV fixture emitted by checks.lua. Uses only Python's standard library."""
import csv
import sqlite3
import sys
from datetime import datetime
from pathlib import Path

# Pin the order as well as the names so positional importers keep working.
HEADERS = {
    "sales": "sold_utc,customer,customer_level,class,race,guild,location,boxes,box_types,"
             "tip_copper,source,ad_sent_utc,ad_channel,rogue,rogue_level,lockpicking,ad_candidates,mail_status",
    "shop": "opened_utc,closed_utc,status,zone,meeting_spot,open_seconds,requests,ads,"
            "jobs_started,boxes,tip_copper,gold_per_hour",
    "advertisements": "sent_utc,channel,zone,lockpicking,message",
    "requests": "requested_utc,channel,shop_open,location,boxes,skill_needed,filter,outcome,invite_status,message",
    "competition": "seen_utc,advertiser,channel,location,price,message",
    "personal_loot": "container,source,unlocked_utc,opened_utc,opened,location,coin_copper,"
                     "item,quantity,rarity,unit_sell_copper,stack_sell_copper",
    "pickpocketing": "picks,picked_utc,enemy,enemy_level,zone,coin_copper,item,quantity,rarity,"
                     "unit_sell_copper,stack_sell_copper",
}

root = Path(sys.argv[1])
tables = {}
db = sqlite3.connect(":memory:")
for path in sorted(root.glob("*.csv")):
    with path.open(encoding="utf-8", newline="") as f:
        header, *rows = csv.reader(f, strict=True)
    assert header == HEADERS[path.stem].split(","), (path.stem, header)
    assert len(header) == len(set(header))
    assert all(len(row) == len(header) for row in rows), path
    tables[path.stem] = [dict(zip(header, row)) for row in rows]
    db.execute(f'CREATE TABLE "{path.stem}" ({", ".join(header)})')
    params = ", ".join("?" for _ in header)
    db.executemany(f'INSERT INTO "{path.stem}" VALUES ({params})', rows)
    for row in tables[path.stem]:
        for key, value in row.items():
            if key.endswith("_utc") and value:
                datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ")

assert set(tables) == set(HEADERS), set(tables)
for name, records in tables.items():
    assert records, name
    assert len(records[0]) <= (18 if name=="sales" else 17)
    assert not any(k.endswith("_id") for k in records[0])
    assert "gender" not in records[0]

sales = tables["sales"]
assert len(sales) == 4
assert all(r["mail_status"]=="" for r in sales)
assert any(r["message"] == 'Rogue, "at bank"\nReady' for r in tables["advertisements"])
assert db.execute("SELECT count(*),sum(tip_copper),sum(boxes) FROM sales WHERE customer=?",
                  ("Three Boxes",)).fetchone() == (1, 20000, 4)
mixed = next(r for r in sales if r["customer"] == "Three Boxes")
assert (mixed["customer_level"], mixed["guild"], mixed["tip_copper"], mixed["box_types"]) == (
    "43", "New guild", "20000", "2 x Iron Lockbox; 2 x Steel Lockbox")
assert mixed["source"] == "organic_request" and not mixed["ad_sent_utc"] and not mixed["ad_candidates"]
tie = next(r for r in sales if r["customer"] == "Tie Buyer")
assert tie["ad_candidates"].startswith("Trade (") and " UTC); YELL (" in tie["ad_candidates"]
assert tie["ad_sent_utc"] and tie["ad_channel"] == "Trade"
assert db.execute("""SELECT customer,advertisements.channel
    FROM sales JOIN advertisements ON ad_sent_utc=sent_utc AND ad_channel=channel""").fetchall() == [("Tie Buyer", "Trade")]
assert any(r["guild"] == "Rogue, Inc." and r["class"] == "ROGUE" and r["race"] == "Human"
           and r["rogue"] == "Joy Keys" for r in sales)
requests = tables["requests"]
assert all(r["invite_status"] == "none" for r in requests)
assert [(r["filter"],r["outcome"]) for r in requests if r["filter"]!="None"] == [("Above skill","filtered")]
assert not set(requests[0]).intersection({"name", "customer", "job_id", "guid", "customer_id"})
assert sum(r["message"] == "Need 250 LP in Ironforge" for r in requests) == 2
assert any(r["boxes"] == "2 x Iron Lockbox; 1 x Steel Lockbox" for r in requests)
assert db.execute("SELECT SUM(tip_copper), SUM(boxes), SUM(jobs_started) FROM shop").fetchone() == (20001,6,2)
assert any(r["open_seconds"] == "10" and float(r["gold_per_hour"]) == 0 for r in tables["shop"])
assert any(r["status"] == "interrupted" and r["open_seconds"] == r["gold_per_hour"] == ""
           for r in tables["shop"])
box, = tables["personal_loot"]
assert (box["container"], box["opened"], box["coin_copper"], box["quantity"], box["rarity"]) == (
    "Waterlogged Footlocker", "1", "203", "3", "Common")
assert (box["item"], box["stack_sell_copper"]) == ("Flash Powder", "0")
ads = tables["competition"]
assert len(ads) == 4 and ads[0] == ads[1]
assert "skill" not in ads[0]
assert (ads[0]["price"], ads[0]["location"]) == ("1g 25s", "Stormwind City")
assert ads[2]["price"] == "free" and ads[2]["location"] == "Ironforge"
pockets = tables["pickpocketing"]
assert all(r["enemy"] == "Dock Thief" and r["enemy_level"] == "43" for r in pockets)
assert db.execute("""SELECT SUM(picks),SUM(coin_copper),SUM(quantity),
    SUM(stack_sell_copper) FROM pickpocketing""").fetchone() == (1,105,3,14)
print("Seven CSVs verified with Python and SQLite. UTC, quoting, privacy, counts and totals passed.")
