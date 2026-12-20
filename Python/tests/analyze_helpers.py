"""analyze_helpers: a canned model transport and dumps for the analysis tests.

The MATLAB test file testAnalyze.m has the same transport rules and the same
dump formats, so both languages are compared with the same reference files.
"""
import json
import shutil
from pathlib import Path

from search_helpers import FIXTURES, PROJECT, fixture

REFERENCE = PROJECT / "verification" / "S2_reference"


def copyRecords(folder, name="records.jsonl"):
    """Copy a fixture file of records into a folder and return the path of the copy."""
    target = Path(folder) / name
    shutil.copyfile(FIXTURES / name, target)
    return str(target)


def cannedModel(log, first=None, replies=None):
    """Return a transport that answers from the model fixture files.

    log receives (address, headers, body) of each request. first is an
    optional list of (status, text) replies returned before the fixtures.
    replies maps a task to a fixture name, in place of the default name.
    """
    queue = list(first or [])
    names = {"screen": "model_screen.json", "extract": "model_extract.json",
             "synthesize": "model_synthesize.json"}
    names.update(replies or {})

    def transport(address, headers, body, timeout):
        """Record the request and return the next queued reply or a fixture."""
        log.append((address, headers, body))
        if queue:
            return queue.pop(0)
        # Choose the fixture from the first words of the user prompt.
        prompt = body["messages"][-1]["content"]
        if prompt.startswith("Topic of interest:"):
            return 200, fixture(names["screen"])
        if prompt.startswith("Title:"):
            return 200, fixture(names["extract"])
        return 200, fixture(names["synthesize"])
    return transport


def screenDump(records):
    """Return the lines "id.score", "id.reason" and "id.basis" of each record."""
    lines = []
    for record in records:
        screen = record["llm"]["screen"]
        score = "null" if screen["score"] is None else "%g" % screen["score"]
        lines += ["%s.score=%s" % (record["id"], score), "%s.reason=%s" % (record["id"], screen["reason"]),
                  "%s.basis=%s" % (record["id"], screen["basis"])]
    return "\n".join(lines) + "\n"


def extractDump(records):
    """Return the extracted texts and the checked quantities of each record."""
    lines = []
    for record in records:
        if "extract" not in record.get("llm", {}):
            lines.append("%s.extract=none" % record["id"])
            continue
        extract = record["llm"]["extract"]
        lines += ["%s.system_studied=%s" % (record["id"], extract["system_studied"]),
                  "%s.key_result=%s" % (record["id"], extract["key_result"])]
        for quantity in extract["quantities"]:
            verified = "true" if quantity["quote_verified"] else "false"
            lines.append("%s.quantity=%s|%s|%s" % (record["id"], quantity["name"], quantity["value"], verified))
    return "\n".join(lines) + "\n"


def withoutTimeLine(markdown):
    """Return a synthesis without its line "> Generated (UTC): ..."."""
    return "\n".join(line for line in markdown.split("\n") if not line.startswith("> Generated (UTC):"))


def promptsSent(log):
    """Return the user prompts of the logged requests, separated by a rule."""
    return "\n=====\n".join(body["messages"][-1]["content"] for _, _, body in log) + "\n"
