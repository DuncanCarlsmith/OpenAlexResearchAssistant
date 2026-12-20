"""test_run_search: test of the script Python/run_search.py.

Kind: verification. The script is run as a replay of the Chladni example
into a temporary folder, with an empty key for every provider, so no request
is sent and no file of the package is changed. MATLAB has no test of this
name, because the Live Script has the same role there.
"""
import contextlib
import io
import os
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python"))

import run_search  # noqa: E402


class RunSearch(unittest.TestCase):
    """Tests of the script run_search.py."""
    def test_a_replay_writes_the_summary_and_sends_no_request(self):
        """Test: a replay writes the summary and sends no request."""
        replies = PROJECT / "examples" / "chladni" / "model_replies"
        before = len(list(replies.glob("*.txt")))
        with tempfile.TemporaryDirectory() as folder:
            printed = io.StringIO()
            with contextlib.redirect_stdout(printed):
                overview = run_search.main(["--output", folder, "--no-browser"])
            self.assertEqual(overview["calls"], 0)
            self.assertIn("Requests to the model: 0", printed.getvalue())
            self.assertTrue(os.path.isfile(overview["html"]))
            self.assertTrue(Path(overview["html"]).name.startswith("chladni_"))
            self.assertEqual(len(list(Path(folder).glob("chladni_*"))), 4)
        self.assertEqual(len(list(replies.glob("*.txt"))), before)

    def test_a_search_text_without_a_topic_is_refused(self):
        """Test: a search text without a topic is refused."""
        with self.assertRaises(SystemExit):
            run_search.main(["Rubin asteroids", "--no-browser"])


if __name__ == "__main__":
    unittest.main()
