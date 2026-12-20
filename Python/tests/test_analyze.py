"""test_analyze: tests of openAlexAnalyze with canned model replies.

Kind: verification, except test_cache_file_name_is_the_sha256_digest, which is
a validation test against a digest computed outside the package with the
program sha256sum. No request leaves the computer. The MATLAB file
tests/testAnalyze.m has the same tests.
"""
import os
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

from analyze_helpers import (REFERENCE, cannedModel, copyRecords, extractDump, promptsSent,  # noqa: E402
                             screenDump, withoutTimeLine)
from openalex_research_assistant import OpenAlexError, defaultParameters, findKey, openAlexAnalyze  # noqa: E402
from search_helpers import fixture  # noqa: E402

TOPIC = "how sand collects at nodal lines"


def wholeSet():
    """Return parameters with all five fixture records in one screening request."""
    P = defaultParameters()
    P["screen"]["batchSize"] = 5
    return P


def run(records, task, log=None, **options):
    """Run a quiet analysis against the canned model."""
    log = log if log is not None else []
    transport = cannedModel(log, options.pop("first", None), options.pop("replies", None))
    options.setdefault("parameters", wholeSet())
    options.setdefault("topic", TOPIC)
    options.setdefault("model", "test-model")
    options.setdefault("apiKey", "TESTKEY")
    return openAlexAnalyze(records, task=task, transport=transport, sleep=lambda s: None, verbose=False, **options)


def reference(name):
    """Return the text of one reference file."""
    return (REFERENCE / name).read_text(encoding="utf-8")


class Analyze(unittest.TestCase):
    """Tests of openAlexAnalyze with canned model replies."""

    def setUp(self):
        """Make a temporary folder with a copy of the test records."""
        self.folder = tempfile.TemporaryDirectory()
        self.records = copyRecords(self.folder.name)

    def tearDown(self):
        """Remove the temporary folder."""
        self.folder.cleanup()

    def test_screen_scores_and_file(self):
        """Test: screen scores and file."""
        log = []
        out = run(self.records, "screen", log)
        scores = [r["llm"]["screen"]["score"] for r in out["records"]]
        self.assertEqual(scores, [4, 2, 5, None, None])
        self.assertEqual(out["records"][1]["llm"]["screen"]["basis"], "title_only")
        self.assertEqual(out["records"][4]["llm"]["screen"]["reason"], "no answer returned for this record")
        self.assertEqual(out["calls"], 1)
        self.assertTrue(out["file"].endswith("records.screen.jsonl") and Path(out["file"]).is_file())
        self.assertEqual(screenDump(out["records"]), reference("screen_dump.txt"))
        self.assertEqual(log[0][0], "https://api.anthropic.com/v1/messages")
        self.assertEqual(log[0][1]["x-api-key"], "TESTKEY")

    def test_screen_in_batches(self):
        """Test: screen in batches."""
        P = wholeSet()
        P["screen"]["batchSize"] = 2
        self.assertEqual(run(self.records, "screen", parameters=P)["calls"], 3)

    def test_second_run_is_answered_from_the_cache(self):
        """Test: second run is answered from the cache."""
        self.assertEqual(run(self.records, "screen")["calls"], 1)
        self.assertEqual(run(self.records, "screen")["calls"], 0)

    def test_cache_file_name_is_the_sha256_digest(self):
        # The reference digest of the text "anthropic|~|m|~|3000|~|s|~|u" was computed with sha256sum.
        """Test: cache file name is the sha256 digest."""
        from openalex_research_assistant import analyze
        cache = Path(self.folder.name) / "cache"
        context = {"P": wholeSet(), "provider": "anthropic", "model": "m", "key": "k", "base": "x",
                   "sleep": None, "cacheFolder": str(cache), "counter": {"calls": 0}, "keyNeeded": False, "maxTokens": wholeSet()["llm"]["maxTokens"],
                   "transport": lambda *a: (200, fixture("model_extract.json"))}
        analyze._complete(context, "s", "u")
        self.assertEqual([p.name for p in cache.iterdir()], [reference("cache_name.txt").strip()])

    def test_cache_file_name_of_one_screening_request(self):
        # The MATLAB suite compares the name of its own cache file with the same reference.
        """Test: cache file name of one screening request."""
        cache = Path(self.folder.name) / "cache"
        out = run(self.records, "screen", cacheFolder=str(cache), limit=1)
        self.assertEqual(out["calls"], 1)
        self.assertEqual([p.name for p in cache.iterdir()], [reference("cache_name_screen_one.txt").strip()])

    def test_extract_checks_quotes(self):
        """Test: extract checks quotes."""
        screened = run(self.records, "screen")
        out = run(screened["file"], "extract", hint="plate size")
        self.assertEqual(out["calls"], 2)
        quantities = out["records"][0]["llm"]["extract"]["quantities"]
        self.assertEqual([q["quote_verified"] for q in quantities], [True, False])
        self.assertNotIn("extract", out["records"][1]["llm"])
        self.assertTrue(out["file"].endswith("records.screen.extract.jsonl"))
        self.assertEqual(extractDump(out["records"]), reference("extract_dump.txt"))

    def test_extract_uses_the_score_limit(self):
        # Scores 4, 2, 5 and two without a score. W1, W3 and W4 have an abstract.
        """Test: extract uses the score limit."""
        screened = run(self.records, "screen")
        self.assertNotIn("extract", run(screened["file"], "extract")["records"][3]["llm"])
        self.assertEqual(run(screened["file"], "extract", minScore=0, cacheFolder="")["calls"], 3)
        self.assertEqual(run(screened["file"], "extract", minScore=5, cacheFolder="")["calls"], 1)
        self.assertEqual(run(self.records, "extract", cacheFolder="")["calls"], 3)
        with self.assertRaises(OpenAlexError) as caught:
            run(screened["file"], "extract", minScore=6)
        self.assertEqual(str(caught.exception), "No record has a screening score of at least 6.")

    def test_long_abstract_is_cut_at_a_word_and_marked(self):
        """Test: long abstract is cut at a word and marked."""
        log = []
        P = wholeSet()
        P["synthesize"]["abstractChars"] = 100
        run(copyRecords(self.folder.name, "records_long.jsonl"), "synthesize", log, parameters=P)
        prompt = promptsSent(log)
        self.assertIn("and collects along the [abstract cut by the program at 100 characters]", prompt)
        self.assertIn("\n" + "x" * 100 + " [abstract cut by the program at 100 characters]", prompt)
        self.assertEqual(prompt, reference("prompt_cut.txt"))

    def test_synthesis_agrees_with_the_reference(self):
        """Test: synthesis agrees with the reference."""
        log = []
        screened = run(self.records, "screen", log)
        extracted = run(screened["file"], "extract", log, hint="plate size")
        out = run(extracted["file"], "synthesize", log)
        self.assertEqual(out["unknown"], ["W999"])
        self.assertFalse(out["cutOff"])
        self.assertEqual(withoutTimeLine(out["text"]), reference("synthesize.md"))
        self.assertEqual(Path(out["file"]).read_text(encoding="utf-8"), out["text"])
        self.assertEqual(promptsSent(log), reference("prompts_sent.txt"))
        # The HTML page beside the Markdown file agrees with the reference page, apart from the time line.
        page = Path(out["html"]).read_text(encoding="utf-8")
        self.assertTrue(out["html"].endswith(".synthesize.html"))
        kept = [line for line in page.split("\n") if not line.startswith("Generated (UTC):")]
        self.assertEqual("\n".join(kept), reference("../S3_reference/synthesize.html"))

    def test_synthesis_has_its_own_token_limit(self):
        """Test: synthesis has its own token limit."""
        log = []
        screened = run(self.records, "screen", log)
        run(screened["file"], "synthesize", log)
        self.assertEqual([entry[-1]["max_tokens"] for entry in log], [3000, 8000])

    def test_cached_replies_need_no_key(self):
        """Test: cached replies need no key."""
        run(self.records, "screen")
        again = openAlexAnalyze(self.records, task="screen", topic=TOPIC, model="test-model", apiKey="",
                                parameters=wholeSet(), verbose=False)
        self.assertEqual(again["calls"], 0)
        with self.assertRaises(OpenAlexError) as caught:
            openAlexAnalyze(self.records, task="screen", topic=TOPIC, model="test-model", apiKey="",
                            parameters=wholeSet(), cacheFolder="", verbose=False)
        self.assertEqual(str(caught.exception),
                         'No API key for the provider "anthropic". Set the environment variable ANTHROPIC_API_KEY.')

    def test_cut_off_reply_is_reported_and_not_cached(self):
        """Test: cut off reply is reported and not cached."""
        replies = {"synthesize": "model_synthesize_cut.json"}
        out = run(self.records, "synthesize", replies=replies)
        self.assertTrue(out["cutOff"])
        self.assertIn("> Reply cut off at the token limit: yes.", out["text"])
        self.assertEqual(run(self.records, "synthesize", replies=replies)["calls"], 1)
        with self.assertRaises(OpenAlexError) as caught:
            run(self.records, "screen", replies={"screen": "model_screen_cut.json"})
        self.assertEqual(str(caught.exception),
                         "The model reply contained no valid JSON. The reply was cut off at the token limit "
                         "of 3000 tokens. Raise llm.maxTokens or lower screen.batchSize.")

    def test_openai_compatible_provider(self):
        """Test: openai compatible provider."""
        log = []
        out = run(self.records, "screen", log, provider="openai", replies={"screen": "model_screen_openai.json"})
        self.assertEqual(out["records"][2]["llm"]["screen"]["score"], 5)
        self.assertEqual(log[0][0], "https://api.openai.com/v1/chat/completions")
        self.assertEqual(log[0][1]["Authorization"], "Bearer TESTKEY")
        self.assertEqual(log[0][2]["messages"][0]["role"], "system")

    def test_request_errors(self):
        """Test: request errors."""
        log, waits = [], []
        out = openAlexAnalyze(self.records, task="screen", topic=TOPIC, model="m", apiKey="k", parameters=wholeSet(),
                              transport=cannedModel(log, [(529, "overloaded")]), sleep=waits.append, verbose=False)
        self.assertEqual((out["calls"], len(log), waits), (1, 2, [2]))
        with self.assertRaises(OpenAlexError) as caught:
            run(self.records, "screen", first=[(401, "bad key TESTKEY")], cacheFolder="")
        self.assertEqual(str(caught.exception), "Model request failed (HTTP 401): bad key [key removed]")

    def test_input_errors(self):
        """Test: input errors."""
        for task, options, message in (
                ("rank", {}, "Task must be one of: screen, extract, synthesize."),
                ("screen", {"topic": "..."}, 'Give a topic with at least 3 letters or digits for the task "screen".'),
                ("synthesize", {"topic": ""}, 'Give a topic with at least 3 letters or digits for the task "synthesize".'),
                ("screen", {"limit": 0}, "No records to analyze."),
                ("screen", {"provider": "other"}, "Provider must be one of: anthropic, openai."),
                ("screen", {"model": ""}, "No model set. Pass a model name, or set the environment variable "
                                           "OPENALEX_RESEARCH_ASSISTANT_MODEL.")):
            with self.assertRaises(OpenAlexError) as caught:
                run(self.records, task, **options)
            self.assertEqual(str(caught.exception), message)

    def test_min_score_without_matching_records(self):
        """Test: min score without matching records."""
        screened = run(self.records, "screen")
        with self.assertRaises(OpenAlexError) as caught:
            run(screened["file"], "synthesize", minScore=6)
        self.assertEqual(str(caught.exception), "No record has a screening score of at least 6.")

    def test_key_from_the_environment(self):
        """Test: key from the environment."""
        os.environ["OPENALEX_RA_TEST_KEY"] = " abc123 "
        self.assertEqual(findKey("OPENALEX_RA_TEST_KEY"), "abc123")
        del os.environ["OPENALEX_RA_TEST_KEY"]
        self.assertEqual(findKey("OPENALEX_RA_TEST_KEY"), "")


if __name__ == "__main__":
    unittest.main()
