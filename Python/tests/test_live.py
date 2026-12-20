"""test_live: tests of openAlexSearch against the live OpenAlex service.

Kind: validation. The requests go to OpenAlex itself, so the tests check
that the service accepts each form of request that the package sends. The
tests are skipped where OpenAlex cannot be reached or refuses the request
for lack of a key or of budget. One run sends seven
requests. The MATLAB file tests/testLive.m has the same tests.
"""
import sys
import unittest
import urllib.error
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))

from openalex_research_assistant import OpenAlexError, openAlexSearch  # noqa: E402

QUERY = "Chladni plate"
SENTENCE = "how sand and powder form Chladni figures on vibrating plates"
FIELDS = ["all", "title_abstract_keywords", "title_abstract", "title"]


def live(*arguments, **options):
    """Run a quiet live search and skip the test where OpenAlex cannot be reached."""
    try:
        return openAlexSearch(*arguments, verbose=False, **options)
    except (urllib.error.URLError, OSError) as error:
        raise unittest.SkipTest("OpenAlex was not reached: %s" % error) from None
    except OpenAlexError as error:
        # Skip where OpenAlex refused the request for lack of a key or of budget. Any other error is a failure.
        if str(error).startswith(("OpenAlex refused the request", "OpenAlex request failed (HTTP 0)")):
            raise unittest.SkipTest(str(error)) from None
        raise


class Live(unittest.TestCase):
    """Tests of openAlexSearch against the live OpenAlex service."""

    def test_narrower_fields_match_fewer_works(self):
        """Test: narrower fields match fewer works."""
        counts = [live(QUERY, maxResults=1, fields=fields)["search"]["total_matching"] for fields in FIELDS]
        self.assertEqual(counts, sorted(counts, reverse=True))
        self.assertGreater(counts[-1], 0)
        self.assertGreater(counts[0], counts[-1])

    def test_semantic_search_with_default_size_and_years(self):
        """Test: semantic search with default size and years."""
        out = live(SENTENCE, mode="semantic", fromYear=1800, toYear=2020)
        self.assertTrue(0 < len(out["records"]) <= 50)
        self.assertTrue(all(record["origin"] == "semantic" for record in out["records"]))
        self.assertTrue(all(1800 <= record["year"] <= 2020 for record in out["records"]))

    def test_both_modes_give_one_set_without_duplicates(self):
        """Test: both modes give one set without duplicates."""
        out = live(QUERY, mode="both", semanticQuery=SENTENCE, maxResults=5)
        ids = [record["id"] for record in out["records"]]
        self.assertEqual(len(ids), len(set(ids)))
        self.assertTrue(5 <= len(ids) <= 10)
        self.assertLessEqual({record["origin"] for record in out["records"]}, {"search", "semantic", "search semantic"})


if __name__ == "__main__":
    unittest.main()
