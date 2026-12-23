"""Run the two models and compare every result with its expectation."""
import json, os, re, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "results"
THEORY = ROOT / "model/token_exchange.spthy"
ALLOY = ROOT / "model/token_exchange.als"
VARIANTS = ("HARDENED", "NAIVE_SCOPE", "NAIVE_AUD", "NAIVE_BINDING", "STRICT_BINDING")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def expectations():
    lemmas = re.findall(r"^lemma\s+(\w+):", THEORY.read_text(), re.M)
    require(len(set(lemmas)) == len(lemmas) == 9, "expected nine distinct lemmas")
    table = {}
    for line in (ROOT / "scripts/expected.tsv").read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        variant, lemma, result = line.split("\t")
        key = variant, lemma
        require(key not in table, f"duplicate expectation: {key}")
        require(result in ("verified", "falsified"), f"bad expectation: {line}")
        table[key] = result
    require(set(table) == {(v, l) for v in VARIANTS for l in lemmas}, "expected all 45 results")
    return table


def run(args, log):
    print("Checking", log.stem, flush=True)
    with log.open("w") as f:
        proc = subprocess.run(args, stdout=f, stderr=subprocess.STDOUT, timeout=int(os.getenv("TIMEOUT", "1800")))
    require(proc.returncode == 0, f"exit {proc.returncode}, see {log}")
    return log.read_text()


def parse_tamarin(text, expected):
    require(text.count("summary of summaries:") == 1, "missing or repeated Tamarin summary")
    summary = text.split("summary of summaries:")[1]
    rows = re.findall(r"^\s*(\w+) \((?:all-traces|exists-trace)\): (verified|falsified)\b", summary, re.M)
    require(len(rows) == len(expected) and dict(rows) == expected, f"unexpected Tamarin results: {rows}")
    return rows


def tamarin(variants):
    summary = OUT / "summary.txt"
    summary.unlink(missing_ok=True)
    require(len(set(variants)) == len(variants) and set(variants) <= set(VARIANTS), "unknown or duplicate variant")
    table = expectations()
    binary = "tamarin-prover"
    log = OUT / "wellformedness.txt"
    check = run([binary, "--derivcheck-timeout=0", THEORY], log)
    require("Theory closed" in check and not re.search(r"(?i)warning|error", check), f"check {log}")
    lines = []
    for v in variants:
        expected = {l: r for (name, l), r in table.items() if name == v}
        text = run([binary, "--prove", "--derivcheck-timeout=0", "-D=" + v, THEORY], OUT / (v + ".txt"))
        rows = parse_tamarin(text, expected)
        lines.extend(f"{v:15} {lemma:32} {result}" for lemma, result in rows)
    save(summary, lines)


def commands():
    source = ALLOY.read_text()
    names = re.findall(r"^(?:run|check)\s+(\w+)", source, re.M)
    rows = re.findall(r"^(?:run|check)\s+(\w+)\s*\{[^}]*\}\s*for\s+(\d+)\s+expect\s+([01])\s*$", source, re.M)
    require(len(set(names)) == len(names) == 13 and names == [r[0] for r in rows], "expected 13 Alloy commands")
    return rows


def parse_alloy(name, bound, expect, text, receipt):
    commands = receipt["commands"]
    require(list(commands) == [name], f"wrong receipt for {name}")
    command = commands[name]
    require(command["overall"] == int(bound), f"wrong search bound for {name}")
    result = "SAT" if command.get("solution") else "UNSAT"
    require(text.split()[-1:] == [result], f"missing or contradictory log for {name}")
    require(result == ("SAT" if expect == "1" else "UNSAT"), f"{name} returned {result}")
    return result


def alloy():
    folder = OUT / "alloy"
    folder.mkdir(exist_ok=True)
    summary = folder / "summary.txt"
    summary.unlink(missing_ok=True)
    rows = commands()
    subprocess.run(["bash", "scripts/get_alloy.sh"], check=True)
    java = [os.getenv("JAVA", "java"), "-jar", "tools/alloy-6.2.0.jar"]
    lines = []
    for i, (name, bound, expect) in enumerate(rows):
        dest = folder / name
        receipt = dest / "receipt.json"
        receipt.unlink(missing_ok=True)
        text = run(java + ["exec", "-f", "-c", str(i), "-t", "text", "-o", dest, ALLOY], folder / (name + ".log"))
        result = parse_alloy(name, bound, expect, text, json.loads(receipt.read_text()))
        lines.append(f"{name:42} {result}")
    save(summary, lines)


def save(path, lines):
    require(lines, "no checks ran")
    path.write_text("\n".join(lines) + "\n")
    print(path.read_text(), end="")
    print(f"All {len(lines)} results match.")


def main(args):
    os.chdir(ROOT)
    OUT.mkdir(exist_ok=True)
    if args == ["alloy"]:
        alloy()
    elif args[:1] == ["tamarin"]:
        tamarin(args[1:] or VARIANTS)
    elif not args:
        tamarin(VARIANTS)
        alloy()
    else:
        raise ValueError("usage: check.sh [tamarin [VARIANT ...] | alloy]")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as e:
        sys.exit(f"Check failed: {e}")
