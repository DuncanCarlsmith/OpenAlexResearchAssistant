"""test_search: tests of openAlexSearch with canned OpenAlex replies.

Kind: verification, except test_metrics_agree_with_hand_calculation, which is
a validation test against values computed by hand from the definitions of the
h and g indices (Hirsch 2005; Egghe 2006). No request leaves the computer.
The MATLAB file tests/testSearch.m has the same tests.
"""
import json
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from openalex_research_assistant import OpenAlexError, defaultParameters, openAlexSearch  # noqa: E402
from openalex_research_assistant.search import SELECT  # noqa: E402
from search_helpers import FIXTURES, REFERENCE, cannedTransport, fixture, recordsDump  # noqa: E402

S4_REFERENCE = PROJECT / "verification" / "S4_reference"


def smallPages():
    """Return parameters with two records per page and small snowball limits."""
    P = defaultParameters()
    P["search"]["perPage"] = 2
    P["snowball"]["topReferences"] = 2
    P["snowball"]["seeds"] = 1
    return P


def run(log=None, first=None, **options):
    """Run a quiet search against the canned transport."""
    log = log if log is not None else []
    options.setdefault("parameters", smallPages())
    options.setdefault("query", "Chladni plate")
    return openAlexSearch(transport=cannedTransport(log, first), sleep=lambda s: None,
                          verbose=False, apiKey="", nowYear=2026, **options)


class Search(unittest.TestCase):
    """Tests of openAlexSearch with canned replies of OpenAlex."""

    def test_paging_collects_all_records(self):
        """Test: paging collects all records."""
        log = []
        out = run(log)
        self.assertEqual([r["id"] for r in out["records"]], ["W1", "W2", "W3", "W4", "W5"])
        self.assertEqual(len(log), 3)
        self.assertEqual(out["search"]["total_matching"], 5)

    def test_record_fields(self):
        """Test: record fields."""
        r = {x["id"]: x for x in run()["records"]}
        self.assertEqual(r["W1"]["abstract"], 'Sagnac loops are-great "quoted" {brace} loops x A&B')
        self.assertEqual(r["W1"]["doi"], "10.1000/abc")
        self.assertEqual(r["W1"]["oa_url"], "https://example.org/1.pdf")
        self.assertEqual(r["W1"]["referenced_works"], ["W10", "W11"])
        self.assertFalse(r["W2"]["has_abstract"])
        self.assertEqual(r["W2"]["authors"], [])
        self.assertTrue(r["W3"]["is_retracted"])
        self.assertEqual(r["W4"]["oa_url"], "https://example.org/4")
        self.assertEqual(r["W5"]["year"], 0)

    def test_max_results_truncates(self):
        """Test: max results truncates."""
        log = []
        out = run(log, maxResults=3)
        self.assertEqual([r["id"] for r in out["records"]], ["W1", "W2", "W3"])
        self.assertEqual(len(log), 2)

    def test_page_is_no_larger_than_the_number_wanted(self):
        """Test: page is no larger than the number wanted."""
        log = []
        given = smallPages()
        out = run(log, maxResults=1, parameters=given)
        self.assertEqual(len(out["records"]), 1)
        self.assertIn("&per_page=1&", log[0])
        # The parameter dict of the caller keeps its values after the call.
        self.assertEqual(given, smallPages())

    def test_filter(self):
        """Test: filter."""
        out = run(fromYear=2015, toYear=2020, minCitations=10, workType="article",
                  orcid="https://orcid.org/0000-0002-1825-0097")
        self.assertEqual(out["search"]["filter"],
                         "from_publication_date:2015-01-01,to_publication_date:2020-12-31,"
                         "cited_by_count:>10,type:article,"
                         "authorships.author.orcid:https://orcid.org/0000-0002-1825-0097")

    def test_author_search_resolves_the_name(self):
        """Test: author search resolves the name."""
        log = []
        out = run(log, query="", author="Ada Lovelace")
        self.assertIn("/authors?search=Ada%20Lovelace&per_page=5", log[0])
        self.assertEqual(out["search"]["filter"], "authorships.author.id:https://openalex.org/A1")
        self.assertEqual(out["search"]["author"], {"chosen": "Ada Lovelace", "others": ["Ada B. Lovelace"]})

    def test_metrics_agree_with_hand_calculation(self):
        # Citations 120, 50, 3, 3, 0: h = 3, with the third count equal to its rank, and g = 5;
        # first year 1998 and current year 2026, so 176 / 29 per year.
        """Test: metrics agree with hand calculation."""
        m = run(query="", author="Ada Lovelace")["metrics"]
        self.assertEqual((m["papers"], m["citations"], m["h_index"], m["g_index"]), (5, 176, 3, 5))
        self.assertEqual(m["scope"], "author")
        self.assertAlmostEqual(m["cites_per_paper"], 35.2)
        self.assertAlmostEqual(m["cites_per_year"], 176 / 29)

    def test_topic_search_has_no_indices(self):
        """Test: topic search has no indices."""
        m = run()["metrics"]
        self.assertEqual(m["scope"], "topic")
        self.assertNotIn("h_index", m)
        self.assertNotIn("g_index", m)

    def test_snowball_adds_references_and_citing_works(self):
        """Test: snowball adds references and citing works."""
        log = []
        out = run(log, snowball="both")
        r = {x["id"]: x for x in out["records"]}
        self.assertEqual(list(r), ["W1", "W2", "W3", "W4", "W5", "W10", "W11", "W20"])
        self.assertEqual((r["W10"]["cited_by_set"], r["W11"]["cited_by_set"]), (3, 2))
        self.assertEqual((r["W10"]["origin"], r["W20"]["origin"]), ("snowball_refs", "snowball_cites"))
        self.assertEqual("\n".join(log) + "\n", (REFERENCE / "addresses.txt").read_text(encoding="utf-8"))
        self.assertEqual(recordsDump(out["records"]), (REFERENCE / "records_dump.txt").read_text(encoding="utf-8"))

    def test_fields_choose_the_search_parameter(self):
        """Test: fields choose the search parameter."""
        names = {"title_abstract_keywords": "search.title_abstract_keywords", "title_abstract": "search.title_and_abstract",
                 "title": "search.title", "all": "search"}
        for fields, name in names.items():
            log = []
            out = run(log, fields=fields)
            self.assertIn("/works?" + name + "=Chladni%20plate&", log[0])
            self.assertEqual(out["search"]["fields"], fields)
        log = []
        self.assertEqual(run(log)["search"]["fields"], "title_abstract_keywords")
        self.assertIn("/works?search.title_abstract_keywords=", log[0])

    def test_semantic_search_sends_one_request(self):
        """Test: semantic search sends one request."""
        log, waits = [], []
        out = openAlexSearch("how sand collects", mode="semantic", fromYear=2000, toYear=2020, workType="article",
                             transport=cannedTransport(log), sleep=waits.append, verbose=False, apiKey="", nowYear=2026)
        self.assertEqual(log, ["https://api.openalex.org/works?search.semantic=how%20sand%20collects"
                               "&filter=publication_year%3A%3E1999%2Cpublication_year%3A%3C2021%2Ctype%3Aarticle"
                               "&per_page=50&page=1&select=" + SELECT.replace(",", "%2C")])
        self.assertEqual(waits, [1.1])
        self.assertEqual([(r["id"], r["origin"]) for r in out["records"]], [("W3", "semantic"), ("W30", "semantic")])
        self.assertEqual((out["search"]["mode"], out["search"]["semantic_query"]), ("semantic", "how sand collects"))

    def test_semantic_search_applies_the_citation_limit_itself(self):
        """Test: semantic search applies the citation limit itself."""
        log = []
        out = run(log, mode="semantic", minCitations=3)
        self.assertNotIn("filter=", log[0])
        self.assertEqual([r["id"] for r in out["records"]], ["W30"])

    def test_both_modes_are_merged(self):
        """Test: both modes are merged."""
        log = []
        out = run(log, mode="both", semanticQuery="how sand collects on a plate")
        origins = [(r["id"], r["origin"]) for r in out["records"]]
        self.assertEqual(origins, [("W1", "search"), ("W2", "search"), ("W3", "search semantic"), ("W4", "search"),
                                   ("W5", "search"), ("W30", "semantic")])
        self.assertIn("search.semantic=how%20sand%20collects%20on%20a%20plate", log[-1])
        self.assertEqual("\n".join(log) + "\n", (S4_REFERENCE / "both_addresses.txt").read_text(encoding="utf-8"))
        self.assertEqual(recordsDump(out["records"]), (S4_REFERENCE / "both_dump.txt").read_text(encoding="utf-8"))

    def test_several_queries_are_merged(self):
        """Test: several queries are merged."""
        log = []
        out = run(log, query=["Chladni plate", " ", "sand figures"])
        self.assertEqual([r["id"] for r in out["records"]], ["W1", "W2", "W3", "W4", "W5"])
        self.assertEqual(out["search"]["queries"], ["Chladni plate", "sand figures"])
        self.assertEqual((out["search"]["query"], out["search"]["total_matching"]), ("Chladni plate | sand figures", 10))
        self.assertEqual(sum("sand%20figures" in address for address in log), 3)

    def test_request_is_repeated_after_status_429(self):
        """Test: request is repeated after status 429."""
        log, waits = [], []
        out = openAlexSearch("x", parameters=smallPages(), transport=cannedTransport(log, [(429, "slow down")]),
                             sleep=waits.append, verbose=False, apiKey="", nowYear=2026)
        self.assertEqual(len(out["records"]), 5)
        self.assertEqual(waits[0], 2)
        self.assertEqual(log[0], log[1])

    def test_refused_request_and_key_removal(self):
        """Test: refused request and key removal."""
        with self.assertRaises(OpenAlexError) as caught:
            run(first=[(403, "forbidden")])
        self.assertEqual(str(caught.exception),
                         "OpenAlex refused the request (HTTP 403). Set a free API key from "
                         "openalex.org in the environment variable OPENALEX_API_KEY.")
        with self.assertRaises(OpenAlexError) as caught:
            openAlexSearch("x", parameters=smallPages(), verbose=False, apiKey="SECRETKEY",
                           transport=cannedTransport([], [(500, "error at api_key=SECRETKEY")]))
        self.assertEqual(str(caught.exception), "OpenAlex request failed (HTTP 500): error at api_key=[key removed]")

    def test_select_list_is_dropped_after_status_400(self):
        """Test: select list is dropped after status 400."""
        log = []
        out = run(log, first=[(400, "bad select")])
        self.assertEqual(len(out["records"]), 5)
        self.assertIn("&select=", log[0])
        self.assertNotIn("&select=", log[1])

    def test_input_errors(self):
        """Test: input errors."""
        for options, message in (
                ({"query": ""}, "Give a query, an author, or an ORCID."),
                ({"snowball": "all"}, "Snowball must be one of: none, refs, cites, both."),
                ({"mode": "fuzzy"}, "Mode must be one of: keyword, semantic, both."),
                ({"fields": "body"}, "Fields must be one of: title_abstract_keywords, title_abstract, title, all."),
                ({"query": "", "author": "Ada Lovelace", "mode": "semantic"}, "A semantic search needs a query."),
                ({"mode": "both", "orcid": "0000-0001-2345-6789"},
                 "A semantic search cannot be limited by ORCID. Give the author name."),
                ({"first": [(200, "not json")]}, "OpenAlex reply was not valid JSON."),
                ({"query": "", "author": "Nobody", "first": [(200, fixture("empty.json"))]},
                 'No OpenAlex author matches "Nobody".')):
            with self.assertRaises(OpenAlexError) as caught:
                run(**options)
            self.assertEqual(str(caught.exception), message)

    def test_export_files_agree_with_the_reference(self):
        """Test: export files agree with the reference."""
        with tempfile.TemporaryDirectory() as folder:
            base = str(Path(folder) / "example")
            out = run(snowball="both", export=base)
            for ending in (".bib", ".ris", ".csv", "_refs.txt"):
                self.assertEqual(Path(base + ending).read_bytes(), (REFERENCE / ("example" + ending)).read_bytes(),
                                 "file " + ending)
            lines = Path(base + ".jsonl").read_text(encoding="utf-8").splitlines()
            self.assertEqual(recordsDump([json.loads(line) for line in lines]), recordsDump(out["records"]))
            manifest = json.loads(Path(base + ".manifest.json").read_text(encoding="utf-8"))
            self.assertEqual((manifest["record_count"], manifest["records_with_abstract"]), (8, 4))
            self.assertEqual(manifest["search"]["snowball"], "both")
            self.assertEqual(len(manifest["guidance_for_models"]), 4)
            self.assertIn("cited_by_set", manifest["fields"])


if __name__ == "__main__":
    unittest.main()
