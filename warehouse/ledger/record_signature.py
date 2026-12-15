"""Record the owner's signature of a class rule, or check the signatures seed against its recorded hash. Slice 6 S10b
(owner ruling 2026-12-14 night). The ONLY writer of seeds/class_value_rule_signed.csv and ledger/signature_hash.txt.

Usage (from the repository root; or from warehouse/ with the paths shortened):

  warehouse\\.venv\\Scripts\\python.exe warehouse\\ledger\\record_signature.py --rule-key R3b --signed-on 2026-12-20
      --instruction "<the owner's words, quoted as given>"
  warehouse\\.venv\\Scripts\\python.exe warehouse\\ledger\\record_signature.py --check

A signature is recorded only on the owner's word. --instruction is that word, quoted; it goes into the seed row's note. The
script refuses: a key that is not a rule key of seed class_value_rule, a key already signed, an empty instruction, an
instruction that is not plain ASCII on one line or that names a fund of the five (or writes one of their CIKs; a pytest
forbids fund names in seeds), a date that is not YYYY-MM-DD, and any append to a seed whose bytes do not match the recorded
hash. It appends one row (rule_key, signed_by owner, signed_on, note) with LF line endings and rewrites the recorded hash.

--check exits 1 when the seed's bytes do not match the recorded hash, 0 when they do. --dry-run prints the row and writes
nothing. --seed, --hash-file, --rules, --wrappers and --brands point at other files (the pytests use temporary copies).

Like the decision store, this guards against accidental edits, not forgery: the hash has no key, and anyone who runs the
script can claim the owner's word. The store records that a signature was given; it does not authenticate it.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import io
import json
import os
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
WAREHOUSE = HERE.parent
SEED = WAREHOUSE / "seeds" / "class_value_rule_signed.csv"
RULES = WAREHOUSE / "seeds" / "class_value_rule.csv"
HASH_FILE = HERE / "signature_hash.txt"
WRAPPERS = WAREHOUSE / "wrappers"
BRANDS = WAREHOUSE / "seeds" / "manager_brand.csv"
HEADER = ["rule_key", "signed_by", "signed_on", "note"]
DATE = re.compile(r"\d{4}-\d{2}-\d{2}")
HASH_LINE = re.compile(r"([0-9a-f]{64})  (\S+)")


def file_hash(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def recorded_hash(hash_file: Path = HASH_FILE) -> str | None:
    """The hash on the file's one non-comment line, or None when there is none."""
    if not hash_file.exists():
        return None
    found = [HASH_LINE.fullmatch(line) for line in hash_file.read_text(encoding="utf-8").splitlines()
             if line.strip() and not line.startswith("#")]
    if len(found) != 1 or found[0] is None:
        return None
    return found[0].group(1)


def check(seed: Path = SEED, hash_file: Path = HASH_FILE) -> list[str]:
    """Problems with the seed against its recorded hash; an empty list means they match."""
    recorded = recorded_hash(hash_file)
    if recorded is None:
        return ["no recorded hash in %s (one line '<sha256>  <seed path>' expected)" % hash_file]
    if not seed.exists():
        return ["the seed %s does not exist" % seed]
    actual = file_hash(seed)
    if actual != recorded:
        return ["the bytes of %s (sha256 %s) do not match the recorded hash %s. A signature is recorded only with "
                "ledger/record_signature.py, on the owner's word; the seed is never edited by hand" % (seed, actual, recorded)]
    return []


def write_hash(seed: Path, hash_file: Path) -> None:
    """Rewrite the hash line, keeping the comment lines above it."""
    comments = []
    if hash_file.exists():
        comments = [line for line in hash_file.read_text(encoding="utf-8").splitlines() if line.startswith("#")]
    rel = seed.relative_to(WAREHOUSE).as_posix() if seed.is_relative_to(WAREHOUSE) else seed.as_posix()
    text = "\n".join(comments + ["%s  %s" % (file_hash(seed), rel)]) + "\n"
    with open(hash_file, "w", encoding="ascii", newline="\n") as fh:
        fh.write(text)


def rule_keys(rules: Path = RULES) -> set[str]:
    with open(rules, encoding="utf-8", newline="") as fh:
        return {row["rule_key"] for row in csv.DictReader(fh)}


def signed_keys(seed: Path = SEED) -> set[str]:
    with open(seed, encoding="utf-8", newline="") as fh:
        return {row["rule_key"] for row in csv.DictReader(fh)}


def fund_words(wrappers: Path = WRAPPERS, brands: Path = BRANDS) -> tuple[list[str], list[str]]:
    """(CIKs without leading zeros, names) of the funds with a wrapper copy: the same list the seeds' fund-name pytest uses."""
    ciks, names = [], set()
    for path in sorted(wrappers.glob("[0-9]*.json")):
        wrapper = json.loads(path.read_text(encoding="utf-8"))
        ciks.append(path.stem.lstrip("0"))
        names.add(wrapper["entity_name"])
        prefix = (wrapper.get("dispatch") or {}).get("rule_prefix")
        if prefix:
            names.add(prefix.replace("_", " "))
    if brands.exists():
        with open(brands, encoding="utf-8", newline="") as fh:
            names |= {row["manager_brand"] for row in csv.DictReader(fh) if row["cik"].lstrip("0") in ciks}
    return ciks, sorted(names)


def names_a_fund(text: str, wrappers: Path = WRAPPERS, brands: Path = BRANDS) -> list[str]:
    ciks, names = fund_words(wrappers, brands)
    hits = []
    if names:
        name_re = re.compile(r"(?<![A-Za-z0-9])(" + "|".join(r"\s+".join(map(re.escape, n.split())) for n in names)
                             + r")(?![A-Za-z0-9])", re.IGNORECASE)
        hits += [m.group(0) for m in name_re.finditer(text)]
    if ciks:
        cik_re = re.compile(r"(?<![0-9])0*(" + "|".join(map(re.escape, ciks)) + r")(?![0-9])")
        hits += [m.group(0) for m in cik_re.finditer(text)]
    return sorted(set(hits))


def row_text(rule_key: str, signed_on: str, instruction: str) -> str:
    """The seed row as CSV text with an LF ending (the note is quoted where it must be, as the existing rows are)."""
    note = 'Signed by the owner on %s. The owner\'s instruction, quoted: "%s"' % (signed_on, instruction)
    buf = io.StringIO()
    csv.writer(buf, lineterminator="\n").writerow([rule_key, "owner", signed_on, note])
    return buf.getvalue()


def validate(rule_key: str, signed_on: str, instruction: str, seed: Path, rules: Path, wrappers: Path = WRAPPERS,
             brands: Path = BRANDS) -> list[str]:
    errs = []
    if rule_key not in rule_keys(rules):
        errs.append("%r is not a rule key of seed class_value_rule" % rule_key)
    elif rule_key in signed_keys(seed):
        errs.append("%r is already signed" % rule_key)
    try:
        if not DATE.fullmatch(signed_on or ""):
            raise ValueError
        dt.date.fromisoformat(signed_on)
    except ValueError:
        errs.append("the date must be YYYY-MM-DD")
    text = (instruction or "").strip()
    if not text:
        errs.append("the owner's instruction, quoted, is required: a signature is recorded only on the owner's word")
    elif not text.isascii() or "\n" in text or "\r" in text:
        errs.append("the instruction must be plain ASCII on one line")
    else:
        hits = names_a_fund(text, wrappers, brands)
        if hits:
            errs.append("the instruction names a fund or writes its CIK (%s); a pytest forbids fund names in seeds: quote the "
                        "words with the fund left out or written as 'one fund'" % ", ".join(hits))
    return errs


def sign(rule_key: str, signed_on: str, instruction: str, seed: Path, hash_file: Path, rules: Path,
         wrappers: Path = WRAPPERS, brands: Path = BRANDS, dry_run: bool = False) -> str:
    """Validate, check the seed against its hash, append the row and rewrite the hash. Returns the row text. Raises
    ValueError and writes nothing when anything is wrong. seed, hash_file and rules have no default: the real files are
    written only through main()."""
    problems = check(seed, hash_file)
    if problems:
        raise ValueError("nothing recorded: " + " | ".join(problems))
    errs = validate(rule_key, signed_on, instruction, seed, rules, wrappers, brands)
    if errs:
        raise ValueError("nothing recorded: " + "; ".join(errs))
    text = row_text(rule_key, signed_on, instruction.strip())
    if dry_run:
        return text
    lock = hash_file.with_name(hash_file.name + ".lock")
    try:
        fd = os.open(str(lock), os.O_CREAT | os.O_EXCL | os.O_WRONLY)
    except FileExistsError:
        raise ValueError("nothing recorded: another record is running (or a stale lock: %s)" % lock)
    try:
        data = seed.read_bytes()
        if b"\r" in data:
            raise ValueError("nothing recorded: the seed holds a carriage return; its bytes must be LF only")
        with open(seed, "ab") as fh:
            if data and not data.endswith(b"\n"):
                fh.write(b"\n")
            fh.write(text.encode("ascii"))
        write_hash(seed, hash_file)
    finally:
        os.close(fd)
        os.remove(str(lock))
    return text


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--check", action="store_true", help="exit 1 when the seed's bytes do not match the recorded hash")
    ap.add_argument("--rule-key")
    ap.add_argument("--signed-on", help="the date the owner signed, YYYY-MM-DD")
    ap.add_argument("--instruction", help="the owner's instruction, quoted as given (required to sign)")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--seed", type=Path, default=SEED)
    ap.add_argument("--hash-file", type=Path, default=HASH_FILE)
    ap.add_argument("--rules", type=Path, default=RULES)
    ap.add_argument("--wrappers", type=Path, default=WRAPPERS)
    ap.add_argument("--brands", type=Path, default=BRANDS)
    args = ap.parse_args(argv)

    if args.check:
        problems = check(args.seed, args.hash_file)
        for p in problems:
            print("PROBLEM " + p)
        if not problems:
            print("%s matches its recorded hash %s" % (args.seed.name, recorded_hash(args.hash_file)))
        return 1 if problems else 0
    if not args.rule_key or not args.signed_on or args.instruction is None:
        print("nothing recorded: --rule-key, --signed-on and --instruction are required (or --check)")
        return 1
    try:
        text = sign(args.rule_key, args.signed_on, args.instruction, args.seed, args.hash_file, args.rules,
                    args.wrappers, args.brands, dry_run=args.dry_run)
    except ValueError as exc:
        print(str(exc))
        return 1
    print(("dry run, nothing written: " if args.dry_run else "recorded: ") + text.rstrip("\n"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
