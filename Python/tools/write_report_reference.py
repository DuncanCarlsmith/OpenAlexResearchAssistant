"""write_report_reference: write the reference files of the report tests.

The files go to verification/S3_reference: the HTML pages that Python writes
from the sample fixture and from the reference synthesis. The test suites of
both languages compare their own pages with these files. Read a changed file
before accepting it.
"""
import sys
import tempfile
from pathlib import Path

# Find the project folder and make the package and the test helpers importable.
PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(PROJECT / "Python" / "tests"))

from openalex_research_assistant import openAlexReport  # noqa: E402
from test_report import FIXTURES, REFERENCE, SYNTHESIS, copyInput  # noqa: E402

REFERENCE.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as folder:
    # Convert the two inputs and keep the pages.
    for source, name in ((FIXTURES / "report_sample.txt", "report_sample"), (SYNTHESIS, "synthesize")):
        out = openAlexReport(copyInput(folder, source, name + ".md"), verbose=False)
        (REFERENCE / (name + ".html")).write_bytes(Path(out["html"]).read_bytes())
print("Wrote", REFERENCE.relative_to(PROJECT))
