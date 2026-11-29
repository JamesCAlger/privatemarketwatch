"""Text slice C task C2 fix round 1 (review M4): every printed example in the three class value lists is a real printed
text, verbatim, from the C0 inventories (docs/c0_instrument_text_inventory.csv, docs/c0_heading_text_inventory.csv). An
empty example means nothing of that kind is printed today and is allowed. The inventories group headings after removing
"(continued)"; an example is compared with the inventory text as written there, case included.
"""
import csv
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parent.parent
LISTS = ["class_category.csv", "class_lien.csv", "class_type.csv"]
INVENTORIES = ["c0_instrument_text_inventory.csv", "c0_heading_text_inventory.csv"]


def inventory_texts():
    texts = set()
    for name in INVENTORIES:
        with open(WAREHOUSE / "docs" / name, encoding="utf-8", newline="") as fh:
            texts |= {row["text"] for row in csv.DictReader(fh)}
    return texts


def examples():
    out = []
    for name in LISTS:
        with open(WAREHOUSE / "seeds" / name, encoding="utf-8", newline="") as fh:
            out += [(name, row["value"], row["printed_example"]) for row in csv.DictReader(fh)]
    return out


def test_every_example_is_printed_verbatim():
    texts = inventory_texts()
    missing = [(n, v, e) for n, v, e in examples() if e and e not in texts]
    assert missing == []


def test_the_check_reads_the_lists_and_the_inventories():
    assert len(inventory_texts()) > 1000
    assert len(examples()) == 14 + 8 + 11
    # a text changed by one character is not found (the check is verbatim, not loose)
    assert "First lien senior secured loan" in inventory_texts()
    assert "First lien senior secured loan." not in inventory_texts()
