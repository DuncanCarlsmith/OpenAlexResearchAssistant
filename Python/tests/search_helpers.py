"""search_helpers: a canned transport and a record dump for the search tests.

The MATLAB test file testSearch.m has the same transport rules and the same
dump format, so both languages are compared with the same reference files.
"""
import csv
import re
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
FIXTURES = PROJECT / "shared" / "test_fixtures"
REFERENCE = PROJECT / "verification" / "S1_reference"


def fixture(name):
    """Return the text of one fixture file."""
    return (FIXTURES / name).read_text(encoding="utf-8")


def cannedTransport(log, first=None):
    """Return a transport that answers from the fixture files.

    log is a list that receives each requested address. first is an optional
    list of (status, text) replies that are returned before the fixtures.
    """
    queue = list(first or [])

    def transport(address, timeout):
        """Record the request and return the next queued reply or a fixture."""
        log.append(address)
        if queue:
            return queue.pop(0)
        # Choose the fixture from the endpoint, the filter and the page number.
        if "/authors?" in address:
            return 200, fixture("authors.json")
        if "filter=openalex%3A" in address:
            return 200, fixture("works_refs.json")
        if "filter=cites%3A" in address:
            return 200, fixture("works_cites.json")
        if "search.semantic=" in address:
            return 200, fixture("works_semantic.json")
        page = re.search(r"[?&]page=(\d+)", address).group(1)
        name = "works_page%s.json" % page if page in ("1", "2", "3") else "empty.json"
        return 200, fixture(name)
    return transport


def recordsDump(records):
    """Return one line "id.field=value" per field of each record."""
    with open(PROJECT / "shared" / "record_fields.csv", newline="", encoding="utf-8") as handle:
        names = [row["name"] for row in csv.DictReader(handle)]
    lines = []
    for record in records:
        for name in names:
            value = record[name]
            # Join a list with "; " and write a logical value as true or false.
            if isinstance(value, list):
                text = "; ".join(value)
            elif isinstance(value, bool):
                text = "true" if value else "false"
            else:
                text = str(value)
            lines.append("%s.%s=%s" % (record["id"], name, text))
    return "\n".join(lines) + "\n"
