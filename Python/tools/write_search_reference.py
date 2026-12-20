"""write_search_reference: write the reference files of the search tests.

The files go to verification/S1_reference: the requested addresses, the dump
of the records and the four export files of the snowball search on the test
fixtures, as Python writes them. The test suites of both languages compare
their own results with these files. Read a changed file before accepting it.
"""
import sys
from pathlib import Path

# Find the project folder and make the package and the test helpers importable.
PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(PROJECT / "Python" / "tests"))

from search_helpers import FIXTURES, REFERENCE, recordsDump  # noqa: E402
from test_search import S4_REFERENCE, run  # noqa: E402

# Run the snowball search on the fixtures and export it into the reference folder.
REFERENCE.mkdir(parents=True, exist_ok=True)
log = []
out = run(log, snowball="both", export=str(REFERENCE / "example"))
(REFERENCE / "addresses.txt").write_text("\n".join(log) + "\n", encoding="utf-8")
(REFERENCE / "records_dump.txt").write_text(recordsDump(out["records"]), encoding="utf-8")
# Remove the two files that are not compared byte for byte.
for ending in (".jsonl", ".manifest.json"):
    (REFERENCE / ("example" + ending)).unlink()
# Write the addresses and the records of a merged keyword and semantic search.
S4_REFERENCE.mkdir(parents=True, exist_ok=True)
log = []
out = run(log, mode="both", semanticQuery="how sand collects on a plate")
(S4_REFERENCE / "both_addresses.txt").write_text("\n".join(log) + "\n", encoding="utf-8")
(S4_REFERENCE / "both_dump.txt").write_text(recordsDump(out["records"]), encoding="utf-8")
print("Wrote", REFERENCE.relative_to(PROJECT))
print("Wrote", S4_REFERENCE.relative_to(PROJECT))
