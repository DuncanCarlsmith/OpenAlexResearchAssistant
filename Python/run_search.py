"""run_search: one whole run of the package from a terminal.

Purpose: Do in Python what the Live Script MATLAB/OpenAlexResearchAssistant.m
    does in MATLAB. Without arguments the script is a replay of the Chladni
    example from its saved model replies, which needs no key and sends no
    request. With a search text and a topic it sends a new search to OpenAlex
    and new requests to a model, and writes a summary of the search results
    as an HTML page and a Markdown file. Requested by Duncan Carlsmith on
    20 December 2026.

Usage, with the project folder as the current folder:
    python3 Python/run_search.py
    python3 Python/run_search.py "Rubin asteroids" "Properties of new asteroids found to date by Rubin Observatory" --hint "size, orbital period, composition"
    python3 Python/run_search.py --help

Outputs: files in the folder output of the project folder, with the date and
    time of the run in each name. The location of the HTML page is printed,
    and the page is opened in the web browser unless --no-browser is given.
"""
import argparse
import json
import shutil
import sys
import time
import webbrowser
from pathlib import Path

# Find the project folder from the location of this file and make the package importable.
PROJECT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(PROJECT / "Python" / "code"))

from openalex_research_assistant import (  # noqa: E402
    defaultParameters, openAlexAnalyze, openAlexKeyStatus, openAlexModels, openAlexSearch)

EXAMPLE = PROJECT / "examples" / "chladni"
KEY_NAMES = {"anthropic": "ANTHROPIC_API_KEY", "openai": "OPENAI_API_KEY"}


def readArguments(arguments, settings, P):
    """readArguments: read the settings of a run from the command line.

    Purpose: Give each setting of the Live Script a command-line form, with
        the settings of the Chladni example and the parameter table as the
        defaults.
    Inputs: arguments (list of str), the words after the script name;
        settings (dict), the content of examples/chladni/settings.json; P
        (dict), the parameters from defaultParameters.
    Outputs: an argparse.Namespace with the fields searchText, topic, hint,
        provider, model, minScore, maxResults, snowball, output, browser.
    Equations: none.
    Simplifications: none.
    Random draw order: no random numbers are used.
    Input checks: argparse stops on an unknown option or a wrong choice.
    Covering tests: tests/test_run_search.py.
    """
    parser = argparse.ArgumentParser(description="Search OpenAlex, screen the works with an AI model, "
                                     "and write an HTML and Markdown summary with clickable references. "
                                     "Without a search text and a topic, the Chladni example is replayed.")
    # Take the search text and the topic as two optional words in order.
    parser.add_argument("searchText", nargs="?", default="", help="words that the works must contain")
    parser.add_argument("topic", nargs="?", default="", help="one sentence on the subject of interest")
    # Take the other settings as named options with the defaults of the example and of the table.
    parser.add_argument("--hint", default=None, help="quantities of interest for the extraction")
    parser.add_argument("--provider", default=settings["provider"], choices=sorted(KEY_NAMES))
    parser.add_argument("--model", default=settings["model"], help="model name as the provider lists it")
    # Take the lowest score and the number of records as whole numbers.
    parser.add_argument("--min-score", dest="minScore", type=int, default=settings["minScore"])
    parser.add_argument("--max-results", dest="maxResults", type=int, default=P["search"]["maxResults"])
    # Take the snowball mode, the output folder and the choice not to open a browser.
    parser.add_argument("--snowball", default="none", choices=["none", "refs", "cites", "both"])
    parser.add_argument("--output", default=str(PROJECT / "output"), help="folder for the files of the run")
    parser.add_argument("--no-browser", dest="browser", action="store_false",
                        help="do not open the summary in a web browser")
    return parser.parse_args(arguments)


def main(arguments=None):
    """main: make one run and return the result of the synthesis.

    Purpose: Replay the Chladni example, or search OpenAlex and have a model
        screen the records, extract the content of the abstracts and write
        the summary, as the Live Script does.
    Inputs: arguments (list of str, optional), the command-line words. By
        default those of the running program.
    Outputs: dict, the output of openAlexAnalyze for the task synthesize,
        with the keys records, text, file, html, calls, cutOff and unknown.
    Equations: none.
    Simplifications: the script does not test a model name with the provider.
    Random draw order: no random numbers are used.
    Input checks: "Give both a search text and a topic, or neither for a
        replay of the example." A missing key of the model is a warning
        here, and openAlexAnalyze stops at the first request that it must
        send.
    Covering tests: tests/test_run_search.py.
    """
    # Read the settings of the example, the parameter table and the command line.
    settings = json.loads((EXAMPLE / "settings.json").read_text(encoding="utf-8"))
    P = defaultParameters()
    run = readArguments(arguments, settings, P)
    # Stop where one of the search text and the topic is given without the other.
    if bool(run.searchText) != bool(run.topic):
        raise SystemExit("Give both a search text and a topic, or neither for a replay of the example.")
    # Treat a run without a search text as a replay of the example.
    live = bool(run.searchText)
    topic = run.topic if live else settings["topic"]
    hint = run.hint if run.hint is not None else ("" if live else settings["hint"])
    # Show the model names of the list and whether the chosen name is in it.
    listed = any(row["provider"] == run.provider and row["model"] == run.model for row in openAlexModels())
    print("Model: %s %s (%s the list shared/models.csv)" % (run.provider, run.model, "in" if listed else "not in"))
    # Decide whether requests to the model are expected, as the Live Script does.
    requestsExpected = (live or hint != settings["hint"] or run.provider != settings["provider"]
                        or run.model != settings["model"] or run.minScore != settings["minScore"])
    # Report the keys that were found, and never a key.
    found = {row["name"]: row for row in openAlexKeyStatus()}
    for name, row in found.items():
        print("Key %s: %s" % (name, row["source"]))
    # Warn where requests are expected and the key of the chosen provider is missing.
    if requestsExpected and not found[KEY_NAMES[run.provider]]["found"]:
        print("WARNING: no key was found under the name %s. The requests to the model will fail."
              % KEY_NAMES[run.provider])
    # Build the base name of the files of this run, with the date and time.
    output = Path(run.output)
    output.mkdir(parents=True, exist_ok=True)
    # Take the date and the time of the start of the run.
    stamp = time.strftime("%Y%m%d_%H%M%S")
    if live:
        # Search OpenAlex by keywords and by meaning and write the export files.
        base = str(output / ("search_" + stamp))
        openAlexSearch(run.searchText, mode="both", semanticQuery=topic, maxResults=run.maxResults,
                       snowball=run.snowball, export=base)
        # Use the records of the search and a folder of replies beside them.
        recordsFile = base + ".jsonl"
        cache = output / "model_replies"
    else:
        # Use the records and the saved model replies of the example.
        base = str(output / ("chladni_" + stamp))
        # Read the records and the replies from the folder of the example.
        recordsFile = str(EXAMPLE / "chladni.jsonl")
        cache = EXAMPLE / "model_replies"
        if requestsExpected:
            # Keep new replies out of the folder of the example, and start from a copy of its saved replies.
            cache = output / "model_replies"
            shutil.copytree(EXAMPLE / "model_replies", cache, dirs_exist_ok=True)
    # Give every call of openAlexAnalyze the same provider, model and folder of replies.
    common = {"provider": run.provider, "model": run.model, "cacheFolder": str(cache), "verbose": live}
    # Score the records, extract the content of the relevant abstracts, and write the summary.
    screened = openAlexAnalyze(recordsFile, task="screen", topic=topic, export=base + ".screen", **common)
    # Extract from the relevant abstracts, then write the summary from the extracted records.
    extracted = openAlexAnalyze(screened["file"], task="extract", hint=hint, minScore=run.minScore,
                                export=base + ".screen.extract", **common)
    overview = openAlexAnalyze(extracted["file"], task="synthesize", topic=topic, minScore=run.minScore,
                               export=base + ".screen.extract.synthesize", **common)
    # Print the number of requests and the location of the HTML page.
    print("Requests to the model: %d" % (screened["calls"] + extracted["calls"] + overview["calls"]))
    print("Summary: %s" % overview["html"])
    # Open the page in the web browser of the system unless the user declined.
    if run.browser:
        webbrowser.open(Path(overview["html"]).resolve().as_uri())
    return overview


if __name__ == "__main__":
    main()
