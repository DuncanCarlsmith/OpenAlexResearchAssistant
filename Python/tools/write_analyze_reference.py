"""write_analyze_reference: write the reference files of the analysis tests.

The files go to verification/S2_reference: the screening and extraction
dumps, the synthesis without its time line, the user prompts sent to the
model, and the name of one cache file, as Python writes them on the test
fixtures. The test suites of both languages compare their own results with
these files. Read a changed file before accepting it.
"""
import hashlib
import sys
import tempfile
from pathlib import Path

# Find the project folder and make the package and the test helpers importable.
PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(PROJECT / "Python" / "tests"))

from analyze_helpers import REFERENCE, copyRecords, extractDump, promptsSent, screenDump, withoutTimeLine  # noqa: E402
from test_analyze import run, wholeSet  # noqa: E402

REFERENCE.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as folder:
    # Run the three tasks in a chain on the fixture records.
    log = []
    screened = run(copyRecords(folder), "screen", log)
    extracted = run(screened["file"], "extract", log, hint="plate size")
    synthesis = run(extracted["file"], "synthesize", log)
    # Write the dumps, the synthesis and the prompts.
    (REFERENCE / "screen_dump.txt").write_text(screenDump(screened["records"]), encoding="utf-8")
    (REFERENCE / "extract_dump.txt").write_text(extractDump(extracted["records"]), encoding="utf-8")
    (REFERENCE / "synthesize.md").write_text(withoutTimeLine(synthesis["text"]), encoding="utf-8")
    (REFERENCE / "prompts_sent.txt").write_text(promptsSent(log), encoding="utf-8")
    # Write the synthesis prompt of two records whose abstracts are cut at 100 characters.
    log = []
    P = wholeSet()
    P["synthesize"]["abstractChars"] = 100
    run(copyRecords(folder, "records_long.jsonl"), "synthesize", log, parameters=P)
    (REFERENCE / "prompt_cut.txt").write_text(promptsSent(log), encoding="utf-8")
    # Write the name of the cache file of a screening of the first record alone.
    cache = Path(folder) / "cache"
    run(copyRecords(folder), "screen", cacheFolder=str(cache), limit=1)
    (REFERENCE / "cache_name_screen_one.txt").write_text(next(cache.iterdir()).name + "\n", encoding="utf-8")
# Write the name of the cache file of the fixed request of the Python digest test.
digest = hashlib.sha256("anthropic|~|m|~|3000|~|s|~|u".encode("utf-8")).hexdigest()
(REFERENCE / "cache_name.txt").write_text(digest + ".txt\n", encoding="utf-8")
print("Wrote", REFERENCE.relative_to(PROJECT))
