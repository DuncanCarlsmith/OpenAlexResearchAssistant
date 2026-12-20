"""test_example: replay of the shipped Chladni example from its saved model replies.

Kind: validation. The example was made in MATLAB with live requests to
OpenAlex and to a model. The replay sends no request and needs no key, so
the tests fail where a prompt of the package no longer agrees, byte for
byte, with the prompt that was sent when the example was made. After a
change of a prompt, of the record fields or of the text sent to the model,
run examples/chladni/makeChladniExample.m again. The MATLAB file
tests/testExample.m has the same tests.
"""
import re
import sys
import tempfile
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))

from openalex_research_assistant import openAlexAnalyze  # noqa: E402

EXAMPLE = PROJECT / "examples" / "chladni"
TOPIC = "how sand and powder form Chladni figures on vibrating plates"
HINT = "plate material, plate size, frequency"
MODEL = "claude-haiku-5-5"


def withoutTimeLine(text):
    """Return a synthesis without its line "> Generated (UTC): ..."."""
    return "\n".join(line for line in text.split("\n") if not line.startswith("> Generated (UTC):"))


class Example(unittest.TestCase):
    """Test of the Chladni example from its saved model replies."""

    def test_replay_sends_no_request_and_gives_the_shipped_overview(self):
        """Test: replay sends no request and gives the shipped overview."""
        with tempfile.TemporaryDirectory() as folder:
            options = {"model": MODEL, "apiKey": "", "cacheFolder": str(EXAMPLE / "model_replies"), "verbose": False}
            screened = openAlexAnalyze(str(EXAMPLE / "chladni.jsonl"), task="screen", topic=TOPIC,
                                       export=str(Path(folder) / "chladni.screen"), **options)
            extracted = openAlexAnalyze(screened["file"], task="extract", hint=HINT,
                                        export=str(Path(folder) / "chladni.screen.extract"), **options)
            overview = openAlexAnalyze(extracted["file"], task="synthesize", topic=TOPIC,
                                       export=str(Path(folder) / "chladni.screen.extract.synthesize"), **options)
        self.assertEqual((screened["calls"], extracted["calls"], overview["calls"]), (0, 0, 0))
        scores = [record["llm"]["screen"]["score"] for record in screened["records"]]
        self.assertEqual((len(scores), sum(score >= 3 for score in scores)), (142, 114))
        self.assertEqual(sum("extract" in record["llm"] for record in extracted["records"]), 91)
        shipped = (EXAMPLE / "chladni.screen.extract.synthesize.md").read_text(encoding="utf-8")
        self.assertEqual(withoutTimeLine(overview["text"]), withoutTimeLine(shipped))
        # The numbers below are quoted in the text of the Live Script MATLAB/OpenAlexResearchAssistant.m.
        records = screened["records"]
        origins = [record["origin"] for record in records]
        self.assertEqual([origins.count(name) for name in ("search", "search semantic", "semantic")], [92, 8, 42])
        years = [record["year"] for record in records]
        self.assertEqual((min(years), max(years), sum(year >= 2000 for year in years)), (1831, 2026, 96))
        relevantBy = [sum(score >= 3 and origin == name for score, origin in zip(scores, origins))
                      for name in ("search", "search semantic", "semantic")]
        self.assertEqual(relevantBy, [68, 8, 38])
        top = max(records, key=lambda record: (record["llm"]["screen"]["score"], record["citations"]))
        self.assertEqual((top["year"], top["citations"]), (1831, 1714))
        quantities = [(record["id"], quantity) for record in extracted["records"] if "extract" in record["llm"]
                      for quantity in record["llm"]["extract"]["quantities"]]
        stated = [(key, quantity) for key, quantity in quantities if quantity["value"] not in (None, "", [])]
        self.assertEqual((len(stated), sum(quantity["quote_verified"] for _, quantity in stated)), (83, 82))
        self.assertEqual(91 - len({key for key, _ in stated}), 53)
        text = overview["text"]
        self.assertEqual((len(text.split()), len(re.findall(r'<a id="ref-\d+">', text)), len(re.findall(r"\(#ref-\d+\)", text))),
                         (2698, 39, 88))
        self.assertIn("Records: 142 read, 40 sent to the model", text)
        self.assertEqual(len(text[text.index("## References"):].split()), 1054)
        self.assertEqual([quantity["value"] for _, quantity in stated if not quantity["quote_verified"]], ["not stated"])
        self.assertEqual(len(list((EXAMPLE / "model_replies").glob("*.txt"))), 110)


if __name__ == "__main__":
    unittest.main()
