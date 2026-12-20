"""test_report: tests of openAlexReport.

Kind: verification. The MATLAB file tests/testReport.m has the same tests,
and both are compared with the files of verification/S3_reference.
"""
import os
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(PROJECT / "Python" / "tests"))

from openalex_research_assistant import OpenAlexError, openAlexReport  # noqa: E402

FIXTURES = PROJECT / "shared" / "test_fixtures"
REFERENCE = PROJECT / "verification" / "S3_reference"
SYNTHESIS = PROJECT / "verification" / "S2_reference" / "synthesize.md"


def copyInput(folder, source, name):
    """Copy a Markdown source into a folder under a new name and return the path."""
    target = Path(folder) / name
    shutil.copyfile(source, target)
    return str(target)


class Report(unittest.TestCase):
    """Tests of openAlexReport."""

    def setUp(self):
        """Make a temporary folder for the files of one test."""
        self.folder = tempfile.TemporaryDirectory()

    def tearDown(self):
        """Remove the temporary folder."""
        self.folder.cleanup()

    def html(self, source, name, **options):
        """Convert a copy of a source file and return the output and the text of the page."""
        out = openAlexReport(copyInput(self.folder.name, source, name), verbose=False, **options)
        return out, Path(out["html"]).read_text(encoding="utf-8")

    def test_sample_agrees_with_the_reference(self):
        """Test: sample agrees with the reference."""
        out, text = self.html(FIXTURES / "report_sample.txt", "report_sample.md")
        self.assertTrue(out["html"].endswith("report_sample.html"))
        self.assertEqual(list(out), ["html"])
        self.assertEqual(text, (REFERENCE / "report_sample.html").read_text(encoding="utf-8"))

    def test_synthesis_agrees_with_the_reference(self):
        """Test: synthesis agrees with the reference."""
        out, text = self.html(SYNTHESIS, "synthesize.md")
        self.assertEqual(text, (REFERENCE / "synthesize.html").read_text(encoding="utf-8"))
        self.assertIn('<a href="#ref-1">', text)
        self.assertIn('<li><a id="ref-1"></a>', text)

    def test_text_is_escaped_and_unsafe_links_are_dropped(self):
        """Test: text is escaped and unsafe links are dropped."""
        out, text = self.html(FIXTURES / "report_sample.txt", "report_sample.md")
        self.assertIn("a raw &lt;b&gt;tag&lt;/b&gt;", text)
        self.assertNotIn("javascript:", text)
        self.assertNotIn("other.html", text)
        self.assertIn('<a href="https://example.org/d%20e">d</a>', text)

    def test_title_and_output(self):
        """Test: title and output."""
        base = str(Path(self.folder.name) / "named")
        out, text = self.html(FIXTURES / "report_sample.txt", "a.md", title="A <title>", output=base)
        self.assertEqual(out["html"], os.path.abspath(base + ".html"))
        self.assertIn("<title>A &lt;title&gt;</title>", text)
        out, text = self.html(FIXTURES / "report_sample.txt", "b.md")
        self.assertIn("<title>Sample report &amp; &lt;tags&gt;</title>", text)
        plain = Path(self.folder.name) / "plain name.md"
        plain.write_text("No heading here.\n", encoding="utf-8")
        text = Path(openAlexReport(str(plain), verbose=False)["html"]).read_text(encoding="utf-8")
        self.assertIn("<title>plain name</title>", text)

    def test_missing_file(self):
        """Test: missing file."""
        with self.assertRaises(OpenAlexError) as caught:
            openAlexReport(str(Path(self.folder.name) / "none.md"), verbose=False)
        self.assertTrue(str(caught.exception).startswith("Markdown file not found: "))


if __name__ == "__main__":
    unittest.main()
