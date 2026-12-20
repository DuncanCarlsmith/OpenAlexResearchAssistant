"""analyze: screen, extract and synthesize records with an AI model.

The MATLAB file MATLAB/code/openAlexAnalyze.m has the same steps, sends the
same prompts, and has the same error messages. The prompts are the text files
of shared/prompts. A synthesis written by the two languages from the same
model reply is identical apart from its time line.
"""
import hashlib
import json
import os
import re
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone
from pathlib import Path

from .export import _splitName, formatReference
from .keys import findKey
from .parameters import _sharedFolder, defaultParameters, validateParameters
from .report import openAlexReport
from .search import OpenAlexError

TASKS = ("screen", "extract", "synthesize")
MODEL_VARIABLE = "OPENALEX_RESEARCH_ASSISTANT_MODEL"
KEY_VARIABLES = {"anthropic": "ANTHROPIC_API_KEY", "openai": "OPENAI_API_KEY"}
RUN_PATTERN = r"(?:\[(?:W\d+[\s,;]*)+\][ \t]*)+"
NO_ABSTRACT = "[NO ABSTRACT AVAILABLE]"
LETTERS = "abcdefghijklmnopqrstuvwxyz"


def _defaultTransport(address, headers, body, timeout):
    """_defaultTransport: post one request to a model API.

    Inputs: address (str); headers (dict); body (dict), sent as JSON;
        timeout (float), the longest wait in s.
    Outputs: (status, text), the HTTP status (int) and the body (str).
    Equations: none.
    """
    data = json.dumps(body).encode("utf-8")
    request = urllib.request.Request(address, data=data, headers=headers, method="POST")
    try:
        # Read the reply of a successful request.
        with urllib.request.urlopen(request, timeout=timeout) as reply:
            return reply.status, reply.read().decode("utf-8")
    except urllib.error.HTTPError as error:
        # Return the status and the body of a refused request.
        return error.code, error.read().decode("utf-8", "replace")


def _prompt(name, values):
    """_prompt: read a prompt file and fill in its placeholders.

    Inputs: name (str), the file name in shared/prompts without .txt;
        values (dict), the text for each placeholder {{key}}.
    Outputs: str, the prompt without white space at its end.
    Equations: none.
    """
    text = (_sharedFolder() / "prompts" / (name + ".txt")).read_text(encoding="utf-8")
    for key, value in values.items():
        text = text.replace("{{" + key + "}}", value)
    return text.rstrip()


def _complete(context, system, user):
    """_complete: send one prompt to the model and return its reply.

    Inputs: context (dict) with P, provider, model, key, keyNeeded, base,
        maxTokens, transport, sleep, cacheFolder and counter; system and user (str),
        the prompts.
    Outputs: (text, cutOff). text is the reply. cutOff is true where the
        model stopped at the token limit. A reply that was not cut off is
        kept in the cache folder and returned from there at the next call.
        A reply from the cache needs no API key.
    Equations: the cache file name is the SHA-256 digest, in hexadecimal, of
        provider|~|model|~|maxTokens|~|system|~|user in UTF-8, with the
        ending .txt. The wait before attempt k + 1 is retryBase^k s.
    """
    P = context["P"]
    maxTokens = context["maxTokens"]
    # Return a reply that the cache folder already holds.
    name = "|~|".join([context["provider"], context["model"], "%d" % maxTokens, system, user])
    cachePath = None
    if context["cacheFolder"]:
        # Name the cache file by the SHA-256 digest of the request.
        cachePath = Path(context["cacheFolder"]) / (hashlib.sha256(name.encode("utf-8")).hexdigest() + ".txt")
        if cachePath.is_file():
            return cachePath.read_text(encoding="utf-8"), False
    # Stop where a request must be sent and no key was found.
    if context["keyNeeded"]:
        raise OpenAlexError('No API key for the provider "%s". Set the environment variable %s.'
                            % (context["provider"], KEY_VARIABLES[context["provider"]]))
    # Build the address, the headers and the body for the provider.
    if context["provider"] == "anthropic":
        address = context["base"] + "/v1/messages"
        headers = {"x-api-key": context["key"], "anthropic-version": P["llm"]["anthropicVersion"],
                   "Content-Type": "application/json"}
        # Write the Anthropic body, with the system prompt in its own field.
        body = {"model": context["model"], "max_tokens": maxTokens, "system": system,
                "messages": [{"role": "user", "content": user}]}
    else:
        # Write the body for an OpenAI-compatible API, with the system prompt as a message.
        address = context["base"] + "/chat/completions"
        headers = {"Authorization": "Bearer " + context["key"], "Content-Type": "application/json"}
        body = {"model": context["model"], "max_tokens": maxTokens,
                "messages": [{"role": "system", "content": system}, {"role": "user", "content": user}]}
    # Send the request up to llm.retryCount times.
    for attempt in range(1, P["llm"]["retryCount"] + 1):
        # Send the request and stop at a success or a final status.
        status, reply = context["transport"](address, headers, body, P["llm"]["timeout"])   # s
        final = status == P["llm"]["successStatus"] or status not in P["llm"]["retryStatus"]
        if final or attempt == P["llm"]["retryCount"]:
            break
        # Wait before the next attempt.
        context["sleep"](P["llm"]["retryBase"] ** attempt)   # s
    context["counter"]["calls"] += 1
    # Report a failed request without the key.
    if status != P["llm"]["successStatus"]:
        if context["key"]:
            reply = reply.replace(context["key"], "[key removed]")
        # Stop with the status and the start of the reply.
        raise OpenAlexError("Model request failed (HTTP %d): %s" % (status, reply[:P["llm"]["errorChars"]]))
    # Read the text and the stop reason from the reply of the provider.
    try:
        data = json.loads(reply)
        if context["provider"] == "anthropic":
            # Join the text parts of an Anthropic reply.
            parts = [part.get("text", "") for part in data["content"] if part.get("type", "text") == "text"]
            text, cutOff = "".join(parts), data.get("stop_reason") == "max_tokens"
        else:
            # Take the first choice of an OpenAI-compatible reply.
            choice = data["choices"][0]
            text, cutOff = choice["message"]["content"] or "", choice.get("finish_reason") == "length"
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        # Report a reply with an unexpected structure.
        raise OpenAlexError("The reply of the model API was not in the expected form.") from None
    if not text:
        raise OpenAlexError("The model returned no text.")
    # Keep a complete reply in the cache folder.
    if cachePath is not None and not cutOff:
        cachePath.parent.mkdir(parents=True, exist_ok=True)
        cachePath.write_text(text, encoding="utf-8")
    return text, cutOff


def _parseJson(context, text, cutOff):
    """_parseJson: return the first JSON array or object in a model reply.

    Inputs: context (dict) with P; text (str), the reply; cutOff (bool),
        true where the reply stopped at the token limit.
    Outputs: the decoded list or dict.
    Equations: none.
    """
    # Remove the code fences that a model may put around JSON.
    stripped = re.sub(r"```(?:json)?", "", text)
    decoder = json.JSONDecoder()
    for start, character in enumerate(stripped):
        # Try each opening bracket in turn.
        if character in "[{":
            # Decode from this bracket and return the first success.
            try:
                return decoder.raw_decode(stripped[start:])[0]
            except ValueError:
                continue
    # Report a reply without JSON, with advice where it was cut off.
    message = "The model reply contained no valid JSON."
    if cutOff:
        message += (" The reply was cut off at the token limit of %d tokens. Raise llm.maxTokens "
                    "or lower screen.batchSize." % context["maxTokens"])
    # Stop with the message.
    raise OpenAlexError(message)


def _hasAbstract(record):
    """_hasAbstract: return true where a record has a usable abstract.

    Inputs: record (dict).
    Outputs: bool.
    Equations: none.
    """
    return record.get("has_abstract") is True and bool(record.get("abstract"))


def _abstractFor(record, limit):
    """_abstractFor: return the abstract text that is sent to the model.

    Inputs: record (dict); limit (int), the largest number of characters.
    Outputs: str, the abstract, or a notice for a record without an
        abstract. An abstract longer than the limit is cut at the last space
        within the limit, or at the limit where it has no space, and gets
        the mark " [abstract cut by the program at <limit> characters]".
    Equations: none.
    """
    if not _hasAbstract(record):
        return NO_ABSTRACT
    abstract = record["abstract"]
    if len(abstract) <= limit:
        return abstract
    # Keep whole words where the cut would fall inside a word.
    kept = abstract[:limit]
    if abstract[limit] != " " and " " in kept:
        kept = kept[:kept.rfind(" ")]
    return kept.rstrip(" ") + " [abstract cut by the program at %d characters]" % limit


def _yearText(record):
    """_yearText: return the year of a record as text.

    Inputs: record (dict).
    Outputs: str, the year, or n.d. for a record without a year.
    Equations: none.
    """
    return "%d" % record["year"] if record["year"] else "n.d."


def _score(record):
    """_score: return the screening score of a record, or zero.

    Inputs: record (dict).
    Outputs: a number; zero for a record without a valid score.
    Equations: none.
    """
    score = record.get("llm", {}).get("screen", {}).get("score")
    return score if isinstance(score, (int, float)) and not isinstance(score, bool) else 0


def _atOrAbove(records, minScore, default):
    """_atOrAbove: keep the records at or above the score limit.

    Inputs: records (list of dict); minScore, the limit of the caller, or
        None; default (number), the limit of the parameter table.
    Outputs: list of dict. All records where no record was screened.
        Otherwise the records whose screening score is at least the limit.
        The function stops with an error where no record reaches the limit.
    Equations: a record without a valid score has the score zero.
    """
    if not any("screen" in r.get("llm", {}) for r in records):
        return records
    limit = minScore if minScore is not None else default
    kept = [r for r in records if _score(r) >= limit]
    # Stop where no record reaches the limit.
    if not kept:
        raise OpenAlexError("No record has a screening score of at least %g." % limit)
    return kept


def _normalize(text):
    """_normalize: return a text in lower case with single spaces.

    Inputs: text (str).
    Outputs: str.
    Equations: none.
    """
    return re.sub(r"\s+", " ", text.lower()).strip()


def _runScreen(context, records, topic):
    """_runScreen: score each record for relevance to a topic.

    Inputs: context (dict); records (list of dict); topic (str).
    Outputs: bool, true where a reply was cut off. Each record gets
        record["llm"]["screen"] with topic, score, reason and basis.
    Equations: a score s is kept where screen.scoreMin <= s <= screen.scoreMax.
    """
    P = context["P"]
    batch = P["screen"]["batchSize"]   # records
    anyCutOff = False
    # Screen the records in groups of screen.batchSize.
    for start in range(0, len(records), batch):
        group = records[start:start + batch]
        # Describe each record of the group by ID, title, year, venue and abstract.
        blocks = ["id: %s\ntitle: %s\nyear: %s\nvenue: %s\nabstract: %s"
                  % (r["id"], r["title"], _yearText(r), r["venue"], _abstractFor(r, P["screen"]["abstractChars"]))
                  for r in group]
        values = {"topic": topic, "reasonWords": "%d" % P["screen"]["reasonWords"], "records": "\n\n".join(blocks)}
        # Ask the model and index its answers by record ID.
        reply, cutOff = _complete(context, context["system"], _prompt("screen", values))
        anyCutOff = anyCutOff or cutOff
        answers = _parseJson(context, reply, cutOff)
        # Index the answers that have an ID.
        byId = {a["id"]: a for a in answers if isinstance(a, dict) and isinstance(a.get("id"), str)}
        for record in group:
            answer = byId.get(record["id"], {})
            # Keep a score that is a number inside the scale.
            score = answer.get("score")
            valid = isinstance(score, (int, float)) and not isinstance(score, bool)
            valid = valid and P["screen"]["scoreMin"] <= score <= P["screen"]["scoreMax"]
            # Take the reason and the basis, with defaults for a missing answer.
            reason = answer.get("reason") if isinstance(answer.get("reason"), str) else "no answer returned for this record"
            basis = answer.get("basis") if isinstance(answer.get("basis"), str) else "abstract"
            if not _hasAbstract(record):
                # Mark a record without an abstract as judged by its title.
                basis = "title_only"
            # Store the screening result in the record.
            result = {"topic": topic, "score": score if valid else None, "reason": reason, "basis": basis}
            record.setdefault("llm", {})["screen"] = result
        context["log"]("  screened %d/%d" % (min(start + batch, len(records)), len(records)))
    return anyCutOff


def _runExtract(context, records, hint, minScore):
    """_runExtract: extract structured content from each abstract.

    Inputs: context (dict); records (list of dict); hint (str), quantities
        of particular interest, or empty; minScore, the lowest screening
        score used, or None for the table value extract.minScore.
    Outputs: bool, true where a reply was cut off. Each record with an
        abstract, and with a score of at least the limit where records were
        screened, gets record["llm"]["extract"], the object returned by the
        model, with quote_verified added to each quantity.
    Equations: quote_verified is true where the quote, in lower case with
        single spaces, is part of the abstract in the same form.
    """
    P = context["P"]
    # Keep the records at or above the score limit that have an abstract.
    todo = [r for r in _atOrAbove(records, minScore, P["extract"]["minScore"]) if _hasAbstract(r)]
    hintLine = "Quantities of particular interest: " + hint if hint else ""
    # Extract from each record that has an abstract.
    anyCutOff = False
    for number, record in enumerate(todo):
        # Ask the model for the content of one abstract.
        values = {"title": record["title"], "hint": hintLine,
                  "abstract": _abstractFor(record, P["extract"]["abstractChars"])}
        reply, cutOff = _complete(context, context["system"], _prompt("extract", values))
        anyCutOff = anyCutOff or cutOff
        # Decode the reply of the model.
        result = _parseJson(context, reply, cutOff)
        if not isinstance(result, dict):
            raise OpenAlexError("The extraction reply was not a JSON object.")
        # Check each quoted quantity against the abstract.
        abstract = _normalize(record["abstract"])
        quantities = [q for q in result.get("quantities") or [] if isinstance(q, dict)]
        for quantity in quantities:
            # Mark the quote as verified where the abstract holds it.
            quote = quantity.get("quote")
            quantity["quote_verified"] = isinstance(quote, str) and bool(quote) and _normalize(quote) in abstract
        # Store the extraction in the record.
        result["quantities"] = quantities
        record.setdefault("llm", {})["extract"] = result
        context["log"]("  extracted %d/%d" % (number + 1, len(todo)))
    return anyCutOff


def _surname(record):
    """_surname: return the family name of the first author of a record.

    Inputs: record (dict).
    Outputs: str; "Unknown author" for a record without authors.
    Equations: none.
    """
    if not record["authors"]:
        return "Unknown author"
    return _splitName(record["authors"][0])[0] or "Unknown author"


def _escape(text):
    """_escape: put a backslash before the characters \\ ` * _ < >.

    Inputs: text (str).
    Outputs: str. Square brackets and parentheses are left alone, because a
        backslash before them starts mathematics in some Markdown readers.
    Equations: none.
    """
    return re.sub(r"([\\`*_<>])", r"\\\1", text)


def _linkCitations(text, byId):
    """_linkCitations: replace bracketed IDs by linked author-year citations.

    Inputs: text (str), with citations such as [W1][W2] or [W1, W2]; byId
        (dict), the records by ID.
    Outputs: (text, order). In the text each run of bracketed IDs becomes
        (Label, year; Label, year), each part a link to #ref-N. An ID that
        is not in byId stays as [ID]. order is the list of cited IDs in the
        order of the reference list.
    Equations: the reference list is ordered by the text key
        family name, tab, year in five digits, tab, title, in lower case.
        Equal labels get the letters a, b, c, ... after the year.
    """
    # Collect the known IDs in the order of their first citation.
    found = []
    for workId in re.findall(r"W\d+", " ".join(re.findall(RUN_PATTERN, text))):
        if workId in byId and workId not in found:
            # Keep the first citation of a known ID.
            found.append(workId)
    # Order the references by family name, year and title.
    order = sorted(found, key=lambda i: "%s\t%05d\t%s" % (_surname(byId[i]).lower(), byId[i]["year"],
                                                          byId[i]["title"].lower()))
    labels, used = {}, {}
    for workId in order:
        # Take the record of the work.
        record = byId[workId]
        # Write the label of one, two or more authors.
        label = _surname(record)
        if len(record["authors"]) == 2:
            label += " & " + (_splitName(record["authors"][1])[0] or "Unknown author")
        # Write et al. for three or more authors.
        elif len(record["authors"]) > 2:
            label += " et al."
        # Add the year, or n.d. for an unknown year.
        label += ", " + _yearText(record)
        labels[workId] = label
        used[label] = used.get(label, 0) + 1
    # Add a letter to each label that occurs more than once.
    seen = {}
    for workId in order:
        label = labels[workId]
        # Number the uses of a repeated label.
        if used[label] > 1:
            seen[label] = seen.get(label, 0) + 1
            labels[workId] = label + LETTERS[(seen[label] - 1) % len(LETTERS)]

    # Define the replacement of one run of bracketed IDs.
    def _replaceRun(match):
        """_replaceRun: return the linked form of one run of bracketed IDs.

        Inputs: match, a regular-expression match of RUN_PATTERN.
        Outputs: str, the links in one pair of parentheses, then the unknown
            IDs in brackets, then a space where the run ended in one.
        Equations: none.
        """
        # Start the lists of links, unknown IDs and IDs already used.
        parts, unknown, done = [], [], []
        for workId in re.findall(r"W\d+", match.group(0)):
            # Use each ID of the run once.
            if workId in done:
                continue
            done.append(workId)
            # Link a known ID and keep an unknown ID in brackets.
            if workId in order:
                parts.append("[%s](#ref-%d)" % (_escape(labels[workId]), order.index(workId) + 1))
            else:
                unknown.append("[" + workId + "]")
        # Join the links in one pair of parentheses and keep a space after the run.
        linked = "(" + "; ".join(parts) + ")" if parts else ""
        tail = " " if match.group(0)[-1] in " \t" else ""
        return linked + "".join(unknown) + tail

    return re.sub(RUN_PATTERN, _replaceRun, text), order


def _runSynthesize(context, records, topic, minScore, source):
    """_runSynthesize: write a cited overview of the records.

    Inputs: context (dict); records (list of dict); topic (str); minScore,
        the lowest screening score used, or None for the table value;
        source (str), the name of the input shown in the first lines.
    Outputs: (markdown, unknown, cutOff). markdown is the overview with a
        provenance block, linked citations and a reference list built from
        the records. unknown is the sorted list of cited IDs that are not
        in the records. cutOff is true where the reply was cut off.
    Equations: records with a screening score are kept where the score is at
        least the limit. The synthesize.maxPapers records with the largest
        score, then the largest citation count, are sent to the model.
    """
    P = context["P"]
    # Keep the records at or above the score limit where records were screened.
    use = _atOrAbove(records, minScore, P["synthesize"]["minScore"])
    # Send the records with the largest score, then the most citations.
    use = sorted(use, key=lambda r: (-_score(r), -r["citations"]))[:P["synthesize"]["maxPapers"]]
    shown = P["synthesize"]["authorsShown"]   # names
    blocks = []
    # Describe each record that is sent.
    for record in use:
        # Describe each record by ID, title, authors, year, venue, citations and abstract.
        authors = ", ".join(record["authors"][:shown]) + (" et al." if len(record["authors"]) > shown else "")
        blocks.append("[%s] %s (%s, %s, %s; %d citations)\n%s"
                      % (record["id"], record["title"], authors, _yearText(record), record["venue"],
                         record["citations"], _abstractFor(record, P["synthesize"]["abstractChars"])))
    values = {"topic": topic, "records": "\n\n".join(blocks)}
    # Ask the model for the overview.
    text, cutOff = _complete(context, context["system"], _prompt("synthesize", values))
    # List the cited IDs that are not records.
    byId = {r["id"]: r for r in records}
    cited = re.findall(r"W\d+", " ".join(re.findall(RUN_PATTERN, text)))
    unknown = sorted(set(cited) - set(byId))
    # Add a warning with the unknown IDs to the text.
    if unknown:
        text += ("\n\n> WARNING: the model cited ids that are not in the record set and must be "
                 "ignored: " + ", ".join(unknown))
    # Link the citations and build the reference list from the records.
    text, order = _linkCitations(text, byId)
    references = []
    for number, workId in enumerate(order):
        # Take the record of the reference.
        record = byId[workId]
        # Write the reference without its DOI address, then the address as a link.
        body = formatReference(record, P)
        address = "https://openalex.org/" + workId
        if record["doi"]:
            # Use the DOI address where the record has a DOI.
            address = "https://doi.org/" + record["doi"]
            body = body[:body.rfind(" https://doi.org/")]
        references.append('- <a id="ref-%d"></a>%s [%s](<%s>)' % (number + 1, body, _escape(address), address))
    # Write the provenance block that opens the output.
    withAbstract = sum(1 for r in use if _hasAbstract(r))
    header = ["> Written by OpenAlexResearchAssistant %s." % P["package"]["version"],
              "> Topic: %s" % topic,
              "> Input: %s" % source,
              "> Model: %s %s" % (context["provider"], context["model"]),
              "> Generated (UTC): %s" % datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
              "> Records: %d read, %d sent to the model, %d of those with an abstract." % (len(records), len(use), withAbstract),
              "> Reply cut off at the token limit: %s." % ("yes" if cutOff else "no"),
              "> An AI model wrote the text below from titles and abstracts. Check each claim against its source.",
              "> The bibliographic data are those of OpenAlex, unchanged, and can be wrong."]
    markdown = "\n".join(header) + "\n\n" + text + "\n\n## References\n\n" + "\n".join(references) + "\n"
    return markdown, unknown, cutOff


def openAlexAnalyze(records, task="screen", topic="", hint="", provider=None, model=None, apiKey=None,
                    baseUrl=None, minScore=None, limit=None, cacheFolder="auto", export="",
                    parameters=None, transport=None, sleep=time.sleep, verbose=True):
    """openAlexAnalyze: digest a set of records with an AI model.

    Purpose: Screen records for relevance to a topic, extract structured
        content from abstracts, or write a cited overview, with checks that
        tie the output of the model to the records. Defined in Sections 3
        and 6 of the design proposal.
    Inputs: records, the path of a .jsonl file written by openAlexSearch or
        by this function, a list of record dicts, or the dict returned by
        openAlexSearch; task (str), one of screen, extract and synthesize;
        topic (str), needed for screen and synthesize; hint (str), for
        extract, quantities of particular interest; provider (str),
        anthropic or openai, by default llm.provider; model (str), by
        default llm.model, then the environment variable
        OPENALEX_RESEARCH_ASSISTANT_MODEL; apiKey (str), by default found by
        findKey under ANTHROPIC_API_KEY or OPENAI_API_KEY; baseUrl (str), by
        default the address of the provider in the parameter table;
        minScore (number), the lowest screening score used, by default
        extract.minScore for extract and synthesize.minScore for synthesize;
        limit (int), the number of records used, from the start, by default
        every record; cacheFolder (str), default "auto" for the folder
        cache.folderName beside the input file, empty for no cache; export (str), the base path of the output file,
        by default the input path without .jsonl, followed by the task;
        parameters, a parameter dict, by default defaultParameters();
        transport, a function (address, headers, body, timeout) -> (status,
        text) used in tests, where the MATLAB function passes the header
        names and values as two inputs and so has five; sleep, a function
        of a time in s, default time.sleep; verbose (bool), default True.
    Outputs: dict with records (list of dict), calls (int, the number of
        requests sent), file (str, the output file, or empty), html (str,
        for synthesize the HTML page written beside the Markdown file by
        openAlexReport, otherwise empty), cutOff (bool), and for synthesize
        text (str) and unknown (list of str).
    Equations: see _runScreen, _runExtract, _runSynthesize and
        _linkCitations.
    Simplifications: the model sees titles and abstracts, not full texts.
        A reply that was cut off is not kept in the cache. The MATLAB
        function writes a JSON null of an extraction back as an empty
        array, and this function keeps the null.
    Random draw order: no random numbers are used.
    Input checks: OpenAlexError with one of these messages.
        "Task must be one of: screen, extract, synthesize."
        'Give a topic with at least <n> letters or digits for the task "<task>".'
        "No records to analyze."
        "No model set. Pass a model name, or set the environment variable
        OPENALEX_RESEARCH_ASSISTANT_MODEL."
        'No API key for the provider "<provider>". Set the environment
        variable <name>.' This error is raised only where a request must be
        sent. Replies in the cache need no key.
        "Model request failed (HTTP <status>): <text>"
        "The reply of the model API was not in the expected form."
        "The model returned no text."
        "The model reply contained no valid JSON." with advice where the
        reply was cut off.
        "The extraction reply was not a JSON object."
        "No record has a screening score of at least <limit>."
        "Provider must be one of: anthropic, openai."
        The parameter messages of validateParameters also apply, and the
        ValueError of findKey for a stored key that is not usable. An error
        of the default transport (no network, timeout) is passed on
        unchanged.
    Covering tests: tests/test_analyze.py.
    """
    # Start from the parameter table and check it.
    P = parameters if parameters is not None else defaultParameters()
    validateParameters(P)
    if task not in TASKS:
        # Reject an unknown task.
        raise OpenAlexError("Task must be one of: screen, extract, synthesize.")
    # Reject a topic with too few letters and digits, such as a row of dots.
    needed = P["analyze"]["minTopicCharacters"]   # characters
    if task != "extract" and sum(1 for character in topic if character.isalnum()) < needed:
        raise OpenAlexError('Give a topic with at least %d letters or digits for the task "%s".' % (needed, task))
    # Read the records from a file, a list or the output of a search.
    base, source = "", "records in memory"
    if isinstance(records, (str, os.PathLike)):
        base, source = re.sub(r"\.jsonl$", "", str(records)), Path(records).name
        # Decode one record per line that is not empty.
        with open(records, encoding="utf-8") as handle:
            records = [json.loads(line) for line in handle if line.strip()]
    elif isinstance(records, dict):
        # Take the records of a search output.
        records = records["records"]
    # Use the first records where a limit was given.
    if limit is not None:
        records = records[:limit]
    if not records:
        # Stop where no record is left.
        raise OpenAlexError("No records to analyze.")
    # Choose the provider, the model and the key.
    provider = provider or P["llm"]["provider"]
    if provider not in KEY_VARIABLES:
        # Stop where the provider is not one of the two known forms of API.
        raise OpenAlexError("Provider must be one of: anthropic, openai.")
    model = model or P["llm"]["model"] or os.environ.get(MODEL_VARIABLE, "")
    if not model:
        # Stop where no model name was found.
        raise OpenAlexError("No model set. Pass a model name, or set the environment variable %s." % MODEL_VARIABLE)
    # Find the key of the provider.
    key = apiKey if apiKey is not None else findKey(KEY_VARIABLES[provider])
    # Leave a missing key until a request must be sent, so that cached replies need no key.
    keyNeeded = not key and transport is None
    # Choose the cache folder beside the input file unless the caller chose one.
    if cacheFolder == "auto":
        cacheFolder = str(Path(base).parent / P["cache"]["folderName"]) if base else ""
    # Take the base address of the provider from the parameter table.
    tableBase = P["llm"]["openaiBaseUrl"] if provider == "openai" else P["llm"]["anthropicBaseUrl"]
    # Collect what every model request needs.
    context = {"P": P, "provider": provider, "model": model, "key": key or "", "sleep": sleep,
               "base": (baseUrl or tableBase).rstrip("/"),
               "transport": transport or _defaultTransport, "cacheFolder": cacheFolder,
               "counter": {"calls": 0}, "system": _prompt("system", {}), "keyNeeded": keyNeeded,
               "log": print if verbose else (lambda message: None)}
    # Use the token limit of the synthesis for its one long reply.
    context["maxTokens"] = P["synthesize"]["maxTokens"] if task == "synthesize" else P["llm"]["maxTokens"]
    out = {"records": records, "file": "", "html": "", "cutOff": False}
    # Choose the base path of the output file.
    base = export or (base + "." + task if base else "")
    # Run the synthesis and write the overview.
    if task == "synthesize":
        # Write the overview as a Markdown file.
        out["text"], out["unknown"], out["cutOff"] = _runSynthesize(context, records, topic, minScore, source)
        if base:
            out["file"] = base + ".md"
            # Write the overview in UTF-8.
            Path(out["file"]).write_bytes(out["text"].encode("utf-8"))
            # Write the overview as an HTML page with links, beside the Markdown file.
            out["html"] = openAlexReport(out["file"], parameters=P, verbose=False)["html"]
            context["log"]("Wrote %s" % out["html"])
        # Warn about cited IDs that are not records.
        if out["unknown"]:
            context["log"]("WARNING: the model cited ids not in the record set: " + ", ".join(out["unknown"]))
    else:
        # Run the task and write the records, with the results, one per line.
        run = _runScreen(context, records, topic) if task == "screen" else _runExtract(context, records, hint, minScore)
        out["cutOff"] = run
        if base:
            # Write one JSON record per line.
            out["file"] = base + ".jsonl"
            lines = "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in records)
            Path(out["file"]).write_bytes(lines.encode("utf-8"))
    # Warn about a reply that stopped at the token limit.
    if out["cutOff"]:
        context["log"]("WARNING: a model reply was cut off at the token limit of %d tokens." % context["maxTokens"])
    out["calls"] = context["counter"]["calls"]
    # Report the output file and the number of requests.
    context["log"]("Wrote %s (%d model requests)" % (out["file"] or "no file", out["calls"]))
    return out
