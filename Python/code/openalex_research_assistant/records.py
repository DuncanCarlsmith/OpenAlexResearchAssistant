"""records: turn one page of OpenAlex works into flat records.

The MATLAB file MATLAB/code/private/recordsFromPage.m has the same steps.
The fields of a record are listed in shared/record_fields.csv.
"""
import json
import re

ENTITIES = (("&lt;", "<"), ("&gt;", ">"), ("&quot;", '"'), ("&#39;", "'"), ("&amp;", "&"))


def _text(value):
    """_text: return a value if it is text, and an empty text otherwise.

    Inputs: value, any decoded JSON value.
    Outputs: str.
    Equations: none.
    """
    return value if isinstance(value, str) else ""


def _number(value):
    """_number: return a value if it is a whole number, and zero otherwise.

    Inputs: value, any decoded JSON value.
    Outputs: int.
    Equations: none.
    """
    return value if isinstance(value, int) and not isinstance(value, bool) else 0


def _path(value, *keys):
    """_path: follow a chain of keys through nested dicts.

    Inputs: value, a decoded JSON value; keys, the names to follow in order.
    Outputs: the value at the end of the chain, or None where a step is
        missing.
    Equations: none.
    """
    for key in keys:
        # Stop at a value that is not a dict.
        if not isinstance(value, dict):
            return None
        value = value.get(key)
    return value


def _shortId(address):
    """_shortId: return the part of an OpenAlex address after the last slash.

    Inputs: address, a str such as "https://openalex.org/W1", or another value.
    Outputs: str, for example "W1"; empty for a value that is not text.
    Equations: none.
    """
    return _text(address).rsplit("/", 1)[-1]


def _rebuildAbstract(index):
    """_rebuildAbstract: rebuild an abstract from the inverted index of OpenAlex.

    Inputs: index, a dict that maps each word to the list of its positions,
        or None.
    Outputs: str, the words in position order joined by single spaces, with
        tags of the form <...> removed and five HTML entities replaced.
    Equations: word w with positions p1, p2, ... is placed at each p of a
        list that has one entry per position; empty entries are left out.
    """
    # Return an empty abstract for a missing index.
    if not isinstance(index, dict) or not index:
        return ""
    # Find the last position of the index.
    positions = [p for places in index.values() for p in places]
    if not positions:
        return ""
    words = [""] * (max(positions) + 1)
    # Place each word at each of its positions.
    for word, places in index.items():
        for p in places:
            words[p] = word
    # Join the words and remove tags.
    text = re.sub(r"<[^>]+>", "", " ".join(w for w in words if w))
    # Replace the five HTML entities, the ampersand last.
    for entity, character in ENTITIES:
        text = text.replace(entity, character)
    return re.sub(r"\s+", " ", text).strip()


def _parseWork(work, origin):
    """_parseWork: flatten one OpenAlex work into a record.

    Inputs: work (dict), one element of the results of an OpenAlex page;
        origin (str), one of search, semantic, snowball_refs and
        snowball_cites.
    Outputs: dict with the fields of shared/record_fields.csv.
    Equations: none.
    """
    # Collect the author names that are not empty.
    authors = [_text(_path(a, "author", "display_name")) for a in work.get("authorships") or []]
    authors = [name for name in authors if name]
    # Remove the address prefix of the DOI.
    doi = re.sub(r"^https?://(dx\.)?doi\.org/", "", _text(work.get("doi")))
    abstract = _rebuildAbstract(work.get("abstract_inverted_index"))
    # Take the PDF address, or the landing page where no PDF is listed.
    openAccess = work.get("best_oa_location")
    oaUrl = _text(_path(openAccess, "pdf_url")) or _text(_path(openAccess, "landing_page_url"))
    # Collect the keyword names that are not empty.
    keywords = [_text(_path(k, "display_name")) for k in work.get("keywords") or []]
    keywords = [name for name in keywords if name]
    return {
        "id": _shortId(work.get("id")),
        "doi": doi,
        "title": _text(work.get("title")),
        "authors": authors,
        "year": _number(work.get("publication_year")),
        "venue": _text(_path(work, "primary_location", "source", "display_name")),
        "type": _text(work.get("type")),
        "citations": _number(work.get("cited_by_count")),
        "volume": _text(_path(work, "biblio", "volume")),
        "issue": _text(_path(work, "biblio", "issue")),
        "first_page": _text(_path(work, "biblio", "first_page")),
        "last_page": _text(_path(work, "biblio", "last_page")),
        "abstract": abstract,
        "has_abstract": bool(abstract),
        "topic": _text(_path(work, "primary_topic", "display_name")),
        "keywords": keywords,
        "language": _text(work.get("language")),
        "is_retracted": work.get("is_retracted") is True,
        "oa_url": oaUrl,
        "referenced_works": [_shortId(x) for x in work.get("referenced_works") or []],
        "related_works": [_shortId(x) for x in work.get("related_works") or []],
        "origin": origin,
        "cited_by_set": 0,
    }


def recordsFromPage(text, origin):
    """recordsFromPage: turn the text of one OpenAlex page into records.

    Purpose: Decode one reply of the works endpoint of OpenAlex and flatten
        each work into a record with the fields of shared/record_fields.csv.
        Defined in Section 3 of the design proposal.
    Inputs: text (str), the JSON text of the reply; origin (str), one of
        search, semantic, snowball_refs and snowball_cites.
    Outputs: (records, count). records is a list of dict. count is the
        number of matching works that OpenAlex reports in meta.count, or 0
        where the reply has none.
    Equations: none.
    Simplifications: of the HTML entities only &lt; &gt; &quot; &#39; and
        &amp; are replaced in an abstract.
    Random draw order: no random numbers are used.
    Input checks: ValueError "OpenAlex reply was not valid JSON." for a text
        that cannot be decoded or has no results.
    Covering tests: tests/test_search.py.
    """
    # Decode the reply and reject one without a list of results.
    try:
        data = json.loads(text)
        results = data["results"]
    # Report a reply that cannot be decoded with one message.
    except (ValueError, KeyError, TypeError):
        raise ValueError("OpenAlex reply was not valid JSON.") from None
    # Flatten each work and read the count of matching works.
    records = [_parseWork(work, origin) for work in results]
    return records, _number(_path(data, "meta", "count"))
