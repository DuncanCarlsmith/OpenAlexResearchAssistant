"""search: query OpenAlex, page through the works, and add snowball records.

The MATLAB file MATLAB/code/openAlexSearch.m has the same steps, requests the
same addresses in the same order, and has the same error messages.
"""
import copy
import re
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import date

from .export import exportRecords
from .keys import findKey
from .metrics import computeMetrics
from .parameters import defaultParameters, validateParameters
from .records import recordsFromPage

SELECT = ("id,doi,title,publication_year,cited_by_count,type,authorships,"
          "primary_location,best_oa_location,biblio,abstract_inverted_index,"
          "primary_topic,keywords,language,is_retracted,referenced_works,related_works")
AUTHOR_SELECT = "id,display_name,works_count,cited_by_count"
BUDGET_WORDS = ("Insufficient budget", "daily_budget")
KEY_REMOVED = "[key removed]"
FIELD_PARAMETERS = {"title_abstract_keywords": "search.title_abstract_keywords",
                    "title_abstract": "search.title_and_abstract", "title": "search.title", "all": "search"}


class OpenAlexError(RuntimeError):
    """Error raised for a failed OpenAlex request or an invalid search."""


def _defaultTransport(address, timeout):
    """_defaultTransport: request one address and return the status and the text.

    Inputs: address (str); timeout (float), the longest wait in s.
    Outputs: (status, text), the HTTP status (int) and the body (str), or 0
        and the error message for a request without a reply (no network,
        timeout).
    Equations: none.
    """
    request = urllib.request.Request(address, headers={"User-Agent": "OpenAlexResearchAssistant"})
    try:
        # Read the reply of a successful request.
        with urllib.request.urlopen(request, timeout=timeout) as reply:
            return reply.status, reply.read().decode("utf-8")
    except urllib.error.HTTPError as error:
        # Return the status and the body of a refused request.
        return error.code, error.read().decode("utf-8", "replace")
    except OSError as error:
        # Report the status 0 for a request without a reply, as the MATLAB function does.
        return 0, str(error)


def _buildAddress(base, path, parameters):
    """_buildAddress: build a request address from its parts.

    Inputs: base (str), the root address; path (str), for example "works";
        parameters, a list of (name, value) pairs in the order of the
        address. A pair with an empty value is left out.
    Outputs: str, base/path?name=value&..., with every value percent-encoded
        except letters, digits and the characters - _ . ~.
    Equations: none.
    """
    pairs = [name + "=" + urllib.parse.quote(str(value), safe="")
             for name, value in parameters if str(value) != ""]
    return base.rstrip("/") + "/" + path + "?" + "&".join(pairs)


def _get(context, path, parameters):
    """_get: request one OpenAlex address, with repeats, and return the text.

    Inputs: context (dict) with P, apiKey, transport and sleep; path (str);
        parameters, a list of (name, value) pairs.
    Outputs: (status, text). The status is the success status, or the bad
        request status, which the caller handles.
    Equations: the wait before attempt k + 1 is retryBase^k s.
    """
    P = context["P"]
    address = _buildAddress(P["search"]["baseUrl"], path, parameters + [("api_key", context["apiKey"])])
    for attempt in range(1, P["search"]["retryCount"] + 1):
        # Request the address and return a successful or a bad-request reply.
        status, text = context["transport"](address, P["search"]["timeout"])   # s
        if status in (P["search"]["successStatus"], P["search"]["badRequestStatus"]):
            return status, text
        # Stop repeating after the last attempt, a final status or an exhausted budget.
        final = status not in P["search"]["retryStatus"] or any(word in text for word in BUDGET_WORDS)
        if final or attempt == P["search"]["retryCount"]:
            break
        # Wait before the next attempt.
        context["sleep"](P["search"]["retryBase"] ** attempt)   # s
    # Remove the key from the message before it is raised.
    if context["apiKey"]:
        text = text.replace(context["apiKey"], KEY_REMOVED)
    # Report a refused request with the advice to set a key.
    if status in P["search"]["refusedStatus"] or any(word in text for word in BUDGET_WORDS):
        raise OpenAlexError("OpenAlex refused the request (HTTP %d). Set a free API key from "
                            "openalex.org in the environment variable OPENALEX_API_KEY." % status)
    raise OpenAlexError("OpenAlex request failed (HTTP %d): %s"
                        % (status, text[:P["search"]["errorChars"]]))


def _fetchWorks(context, parameters, maxResults, origin, perPage):
    """_fetchWorks: page through the works endpoint and return records.

    Inputs: context (dict); parameters, a list of (name, value) pairs for
        the search, the filter and the sort; maxResults (int), the largest
        number of records; origin (str); perPage (int), records per page.
    Outputs: (records, count), a list of dict and the number of matching
        works that OpenAlex reports for the first page.
    Equations: paging stops when a page has fewer than perPage records, when
        page * perPage reaches search.maxResultsLimit, or at maxResults.
    """
    P = context["P"]
    records, count, page, useSelect = [], 0, 1, True
    while len(records) < maxResults:
        # Request one page, with the select list unless OpenAlex rejected it.
        pageParameters = parameters + [("per_page", perPage), ("page", page)]
        if useSelect:
            pageParameters.append(("select", SELECT))
        # Send the request for the page.
        status, text = _get(context, "works", pageParameters)
        if status == P["search"]["badRequestStatus"]:
            # Repeat once without the select list, then report the failure.
            if not useSelect:
                raise OpenAlexError("OpenAlex request failed (HTTP %d): %s"
                                    % (status, text[:P["search"]["errorChars"]]))
            useSelect = False
            continue
        # Flatten the works of the page.
        try:
            pageRecords, pageCount = recordsFromPage(text, origin)
        except ValueError as error:
            raise OpenAlexError(str(error)) from None
        # Keep the count of matching works from the first page.
        if page == 1:
            count = pageCount
        # Collect the records of the page and report the progress.
        records.extend(pageRecords)
        context["log"]("  page %d: %d works so far" % (page, len(records)))
        # Stop at a short page or at the paging limit of OpenAlex.
        if len(pageRecords) < perPage or page * perPage >= P["search"]["maxResultsLimit"]:
            break
        page += 1
        context["sleep"](P["search"]["pagePause"])   # s
    return records[:maxResults], count


def _resolveAuthor(context, name):
    """_resolveAuthor: return the OpenAlex ID of the best match of a name.

    Inputs: context (dict); name (str), an author display name.
    Outputs: (authorId, description). authorId is an address such as
        https://openalex.org/A1. description is a dict with chosen (str) and
        others (list of str), the display names.
    Equations: none.
    """
    P = context["P"]
    parameters = [("search", name), ("per_page", P["search"]["authorCandidates"]), ("select", AUTHOR_SELECT)]
    status, text = _get(context, "authors", parameters)
    # Read the ID and the display name of each candidate.
    ids = re.findall(r'"id"\s*:\s*"([^"]*)"', text)
    names = re.findall(r'"display_name"\s*:\s*"([^"]*)"', text)
    # Report a name without a match.
    if status != P["search"]["successStatus"] or not ids:
        raise OpenAlexError('No OpenAlex author matches "%s".' % name)
    context["log"]("Author match: %s -> %s" % (names[0], ids[0]))
    return ids[0], {"chosen": names[0], "others": names[1:]}


def _snowballRefs(context, records):
    """_snowballRefs: fetch the works cited most often by the records.

    Inputs: context (dict); records (list of dict).
    Outputs: list of dict with origin snowball_refs and cited_by_set set.
    Equations: for each work W outside the set, n(W) is the number of
        records that list W in referenced_works. The snowball.topReferences
        works with the largest n are fetched, ties in ascending order of ID.
    """
    P = context["P"]
    have = {r["id"] for r in records}
    counts = {}
    # Count the records that cite each work outside the set.
    for record in records:
        for reference in record["referenced_works"]:
            # Count a reference that is not a record of the set.
            if reference and reference not in have:
                counts[reference] = counts.get(reference, 0) + 1
    # Rank by count, then by ID, and keep the top works.
    ranked = sorted(counts, key=lambda workId: (-counts[workId], workId))
    ranked = ranked[:P["snowball"]["topReferences"]]
    context["log"]("snowball (references): fetching %d works" % len(ranked))
    # Fetch the ranked works in groups of snowball.idsPerRequest IDs.
    step = P["snowball"]["idsPerRequest"]
    new = []
    for start in range(0, len(ranked), step):
        # Fetch one group of IDs with one filter.
        chunk = ranked[start:start + step]
        parameters = [("filter", "openalex:" + "|".join(chunk))]
        fetched, _ = _fetchWorks(context, parameters, len(chunk), "snowball_refs", len(chunk))
        # Collect the fetched records.
        new.extend(fetched)
    # Record the count of citing records in each new record.
    for record in new:
        record["cited_by_set"] = counts.get(record["id"], 0)
    return new


def _snowballCites(context, records):
    """_snowballCites: fetch works that cite the most-cited records.

    Inputs: context (dict); records (list of dict).
    Outputs: list of dict with origin snowball_cites, without works that are
        already in the set.
    Equations: the seeds are the snowball.seeds records with the largest
        citation counts, ties in the order of the set. For each seed the
        snowball.perSeed most-cited citing works are fetched.
    """
    P = context["P"]
    have = {r["id"] for r in records}
    new = []
    # Take the records with the largest citation counts as seeds.
    seeds = sorted(records, key=lambda r: -r["citations"])[:P["snowball"]["seeds"]]
    for seed in seeds:
        # Fetch the most-cited works that cite the seed.
        parameters = [("filter", "cites:" + seed["id"]), ("sort", "cited_by_count:desc")]
        perSeed = P["snowball"]["perSeed"]
        fetched, _ = _fetchWorks(context, parameters, perSeed, "snowball_cites", perSeed)
        # Keep the works that are not in the set yet.
        for record in fetched:
            if record["id"] not in have:
                # Mark the work as present and collect its record.
                have.add(record["id"])
                new.append(record)
    return new


def openAlexSearch(query="", maxResults=None, fromYear=None, toYear=None, minCitations=None,
                   workType="", author="", orcid="", sort="cited_by_count:desc", apiKey=None,
                   mode=None, fields=None, semanticQuery="", snowball="none", export="", parameters=None,
                   transport=None, sleep=time.sleep, verbose=True, nowYear=None):
    """openAlexSearch: search OpenAlex and return a set of records.

    Purpose: Query the works of the OpenAlex index by keywords, by meaning,
        by author or by ORCID, flatten them into records, add related works
        by citation snowballing, compute the statistics of the set and
        write the export files. Defined in Sections 3 and 6 of the design
        proposal and changed in Stage S4b.
    Inputs: query (str, or list of str for several keyword searches whose
        records are merged); maxResults (int, records, for each query),
        fromYear and toYear (int, year) and minCitations (int, citations),
        each replacing the value of the parameter table when given; workType
        (str), an OpenAlex work type, default "" for every type; author
        (str), a display name, default "" for none; orcid (str), default
        "" for none; sort (str), an OpenAlex sort key of the keyword search,
        default "cited_by_count:desc"; apiKey
        (str), by default the key found by findKey under OPENALEX_API_KEY;
        mode (str), one of keyword, semantic and both, by default
        search.mode; fields (str), the fields matched by a keyword search,
        one of title_abstract_keywords, title_abstract, title and all, by
        default search.fields; semanticQuery (str), the sentence or
        paragraph of the semantic search, by default the first query;
        snowball (str), one of none, refs, cites and both, default none;
        export (str), the base path of the export files, default "" for
        none; parameters, a parameter dict, by default defaultParameters(),
        which is copied and not changed; transport, a
        function (address, timeout) -> (status, text) used in tests; sleep,
        a function of a time in s, default time.sleep; verbose (bool), default
        True; nowYear (int), by default the current year.
    Outputs: dict with records (list of dict, fields of
        shared/record_fields.csv), metrics (dict from computeMetrics) and
        search (dict with query, queries, mode, fields, semantic_query,
        filter, sort, max_results, snowball, author and total_matching). The field origin of a record is search for a
        keyword search, semantic, "search semantic" for a work found by
        both, or snowball_refs or snowball_cites. The MATLAB function also
        returns out.papers, the same set as a table, which Python lacks.
    Equations: the statistics are equations (1) to (3) of computeMetrics.
        total_matching is the sum, over the keyword queries, of the number
        of matching works that OpenAlex reports.
    Simplifications: the author name is resolved to the first match of
        OpenAlex. At most search.maxResultsLimit records can be paged. A
        semantic search returns at most search.semanticMaxResults records in
        the order of OpenAlex, without the sort key. OpenAlex has no
        citation filter for a semantic search, so the records of a semantic
        search at or below minCitations are removed after the request.
    Random draw order: no random numbers are used.
    Input checks: OpenAlexError with one of these messages.
        "Give a query, an author, or an ORCID."
        "Snowball must be one of: none, refs, cites, both."
        "Mode must be one of: keyword, semantic, both."
        "Fields must be one of: title_abstract_keywords, title_abstract,
        title, all."
        "A semantic search needs a query."
        "A semantic search cannot be limited by ORCID. Give the author name."
        'No OpenAlex author matches "<name>".'
        "OpenAlex refused the request (HTTP <status>). Set a free API key
        from openalex.org in the environment variable OPENALEX_API_KEY."
        "OpenAlex request failed (HTTP <status>): <text>"
        "OpenAlex reply was not valid JSON."
        The parameter messages of validateParameters also apply, and the
        ValueError of findKey for a stored key that is not usable. A
        request that gets no reply (no network, timeout) ends with
        "OpenAlex request failed (HTTP 0): <text>".
    Covering tests: tests/test_search.py.
    """
    # Start from the parameter table and apply the options that were given.
    P = copy.deepcopy(parameters) if parameters is not None else defaultParameters()
    given = {"maxResults": maxResults, "fromYear": fromYear, "toYear": toYear, "minCitations": minCitations,
             "mode": mode, "fields": fields}
    # Replace a table value by each option that was given.
    for name, value in given.items():
        if value is not None:
            P["search"][name] = value
    # Reject an unknown mode and unknown fields before the table check names them.
    if P["search"]["mode"] not in ("keyword", "semantic", "both"):
        raise OpenAlexError("Mode must be one of: keyword, semantic, both.")
    if P["search"]["fields"] not in FIELD_PARAMETERS:
        # Stop with the list of the fields.
        raise OpenAlexError("Fields must be one of: title_abstract_keywords, title_abstract, title, all.")
    # Check every parameter against its rule.
    validateParameters(P)
    mode = P["search"]["mode"]
    # List the queries that are not empty.
    queries = [text.strip() for text in ([query] if isinstance(query, str) else query) if text.strip()]
    semanticText = semanticQuery.strip() or (queries[0] if queries else "")
    # Reject an unknown snowball mode.
    if snowball not in ("none", "refs", "cites", "both"):
        raise OpenAlexError("Snowball must be one of: none, refs, cites, both.")
    # Collect what every request needs.
    context = {"P": P, "transport": transport or _defaultTransport, "sleep": sleep,
               "apiKey": apiKey if apiKey is not None else findKey("OPENALEX_API_KEY"),
               "log": print if verbose else (lambda message: None)}
    filters, authorInfo, total = [], None, 0
    # Reject a search without a subject.
    if not (queries or author or orcid):
        raise OpenAlexError("Give a query, an author, or an ORCID.")
    if mode != "keyword" and not semanticText:
        # Stop where the semantic search has no text.
        raise OpenAlexError("A semantic search needs a query.")
    if mode != "keyword" and orcid:
        raise OpenAlexError("A semantic search cannot be limited by ORCID. Give the author name.")
    # Build the filter of the keyword search and the filter of the semantic search.
    semanticFilters = []
    if P["search"]["fromYear"] is not None:
        filters.append("from_publication_date:%d-01-01" % P["search"]["fromYear"])
        # Limit the semantic search by year.
        semanticFilters.append("publication_year:>%d" % (P["search"]["fromYear"] - 1))
    # Add the upper year limit.
    if P["search"]["toYear"] is not None:
        filters.append("to_publication_date:%d-12-31" % P["search"]["toYear"])
        semanticFilters.append("publication_year:<%d" % (P["search"]["toYear"] + 1))
    # Add the citation limit to the keyword filter.
    if P["search"]["minCitations"] > 0:
        # Keep the works cited more often than the limit.
        filters.append("cited_by_count:>%d" % P["search"]["minCitations"])
    # Add the work type.
    if workType:
        filters.append("type:" + workType)
        semanticFilters.append("type:" + workType)
    # Add the author to the filter, by ORCID or by the resolved name.
    if orcid:
        filters.append("authorships.author.orcid:https://orcid.org/" + orcid.replace("https://orcid.org/", ""))
    # Resolve an author name to an OpenAlex ID.
    elif author:
        authorId, authorInfo = _resolveAuthor(context, author)
        filters.append("authorships.author.id:" + authorId)
        # Limit the semantic search to the author too.
        semanticFilters.append("authorships.author.id:" + authorId)
    limit = min(P["search"]["maxResults"], P["search"]["maxResultsLimit"])
    # Request no more works per page than are wanted.
    perPage = min(P["search"]["perPage"], limit)
    records, have = [], {}
    if mode in ("keyword", "both"):
        # Run one keyword search per query, or one search by author alone.
        searchName = FIELD_PARAMETERS[P["search"]["fields"]]
        for text in (queries or [""]):
            requestParameters = [(searchName, text), ("filter", ",".join(filters)), ("sort", sort)]
            # Page through the works of the query.
            fetched, count = _fetchWorks(context, requestParameters, limit, "search", perPage)
            total += count
            # Append the records that are not in the set yet.
            new = [record for record in fetched if record["id"] not in have]
            for record in new:
                have[record["id"]] = record
            # Collect the new records and report the query.
            records.extend(new)
            context["log"]('OpenAlexResearchAssistant: keyword search "%s": %d matching works, %d retrieved, %d new.'
                           % (text, count, len(fetched), len(new)))
    if mode in ("semantic", "both"):
        # Run the semantic search with one request, after the pause that OpenAlex asks for.
        semanticLimit = min(limit, P["search"]["semanticMaxResults"])
        context["sleep"](P["search"]["semanticPause"])   # s
        requestParameters = [("search.semantic", semanticText), ("filter", ",".join(semanticFilters))]
        # Send the one request of the semantic search.
        fetched, count = _fetchWorks(context, requestParameters, semanticLimit, "semantic", semanticLimit)
        # Remove the works at or below the citation limit, which OpenAlex cannot filter here.
        fetched = [record for record in fetched if record["citations"] > P["search"]["minCitations"]
                   or P["search"]["minCitations"] == 0]
        new = 0
        for record in fetched:
            # Merge the works into the set.
            if record["id"] in have:
                # Mark a work that the keyword search found too.
                have[record["id"]]["origin"] = "search semantic"
            else:
                # Append a work found by the semantic search alone.
                have[record["id"]] = record
                records.append(record)
                new += 1
        # Report the semantic search.
        context["log"]("OpenAlexResearchAssistant: semantic search: %d retrieved, %d new." % (len(fetched), new))
    # Add the snowball records that are not in the set yet.
    added = []
    if snowball in ("refs", "both"):
        added += _snowballRefs(context, records)
    # Add the works that cite the most-cited records.
    if snowball in ("cites", "both"):
        added += _snowballCites(context, records)
    ids = {r["id"] for r in records}
    # Append each added record whose ID is new.
    for record in added:
        if record["id"] not in ids:
            ids.add(record["id"])
            # Append the record to the set.
            records.append(record)
    context["log"]("OpenAlexResearchAssistant: %d records in the set." % len(records))
    # Compute the statistics and describe the search.
    isAuthorSearch = bool(orcid or author)
    metrics = computeMetrics(records, isAuthorSearch, nowYear or date.today().year)
    search = {"query": " | ".join(queries), "queries": queries, "mode": mode, "fields": P["search"]["fields"],
              "semantic_query": semanticText if mode != "keyword" else "",
              "filter": ",".join(filters), "sort": sort, "max_results": limit, "snowball": snowball,
              "author": authorInfo, "total_matching": total}
    # Write the export files where a base path was given.
    if export:
        exportRecords(records, export, search, metrics, P, verbose)
    return {"records": records, "metrics": metrics, "search": search}

