"""export: write a set of records to the export files.

The MATLAB files MATLAB/code/private/exportRecords.m, formatReference.m,
splitName.m and pageRange.m have the same steps. The BibTeX, RIS, CSV and
reference-list files of the two languages are identical byte for byte.
"""
import json
import re
from datetime import datetime, timezone

from .parameters import _readSharedCsv, _sharedFolder

BIBTEX_TYPES = {"article": ("article", "journal"), "book": ("book", "publisher"),
                "book-chapter": ("incollection", "booktitle"),
                "dissertation": ("phdthesis", "school")}
RIS_TYPES = {"article": "JOUR", "book": "BOOK", "book-chapter": "CHAP",
             "dissertation": "THES", "preprint": "UNPB"}
RIS_FIELDS = (("JO", "venue"), ("VL", "volume"), ("IS", "issue"),
              ("SP", "first_page"), ("EP", "last_page"))


def _splitName(full):
    """_splitName: split a display name into family name and given names.

    Inputs: full (str), for example "Niels Henrik Bohr" or "Bohr, Niels".
    Outputs: (last, first), both str. A name with a comma is split at the
        first comma. Otherwise the last word is the family name.
    Equations: none.
    """
    full = full.strip()
    # Split a name of the form "family, given" at the comma.
    if "," in full:
        last, _, first = full.partition(",")
        return last.strip(), first.strip()
    # Take the last word as the family name.
    words = full.split()
    if len(words) <= 1:
        return full, ""
    return words[-1], " ".join(words[:-1])


def _pageRange(record, separator):
    """_pageRange: return the page range of a record.

    Inputs: record (dict); separator (str) placed between the two pages.
    Outputs: str, "first<separator>last" where both pages exist and differ,
        the first page alone otherwise.
    Equations: none.
    """
    first, last = record["first_page"], record["last_page"]
    if first and last and first != last:
        return first + separator + last
    return first


def _texEscape(text):
    """_texEscape: put a backslash before the characters & % $ # _.

    Inputs: text (str).
    Outputs: str.
    Equations: none.
    """
    return re.sub(r"([&%$#_])", r"\\\1", text)


def _bibKeys(records):
    """_bibKeys: return one BibTeX key per record.

    Inputs: records (list of dict).
    Outputs: list of str. A key is the family name of the first author in
        lower case without characters other than a to z and digits, or anon,
        followed by the year. A repeated key gets the letter b, c, ...
    Equations: none.
    """
    used, keys = {}, []
    for record in records:
        # Reduce the family name of the first author to letters and digits.
        last = _splitName(record["authors"][0])[0] if record["authors"] else ""
        last = re.sub(r"[^a-z0-9]", "", last.lower()) or "anon"
        key = "%s%d" % (last, record["year"])
        # Count the uses of the key and add a letter from the second use on.
        used[key] = used.get(key, 0) + 1
        if used[key] > 1:
            key += chr(ord("a") + used[key] - 1)
        # Store the key of the record.
        keys.append(key)
    return keys


def formatReference(record, P):
    """formatReference: return one line of a reference list for a record.

    Purpose: Write a reference in an author-year form from the fields of a
        record, for the file <base>_refs.txt and for the reference list of a
        synthesis. Defined in Section 3 of the design proposal.
    Inputs: record (dict); P, the parameter dict. Reads
        P["reference"]["maxAuthors"], the number of names before et al.
    Outputs: str, "Family, I. I., & Family, I. (year). Title. Venue,
        volume(issue), first-last. https://doi.org/<doi>". The year is n.d.
        for a record without a year. A part without content is left out.
    Equations: none.
    Simplifications: an initial is the first character of each given name.
    Random draw order: no random numbers are used.
    Input checks: none.
    Covering tests: tests/test_search.py.
    """
    names = []
    for author in record["authors"]:
        # Write the family name and the initials of the given names.
        last, first = _splitName(author)
        initials = " ".join(word[0].upper() + "." for word in first.split())
        names.append((last + ", " + initials).strip().rstrip(","))
    # Join the names, with et al. after the largest number of names.
    limit = P["reference"]["maxAuthors"]
    if not names:
        authors = "Unknown author"
    # Write one name alone and several names with an ampersand before the last.
    elif len(names) == 1:
        authors = names[0]
    elif len(names) <= limit:
        # Join a short list with commas and an ampersand.
        authors = ", ".join(names[:-1]) + ", & " + names[-1]
    else:
        # Write the first names of a long list, followed by et al.
        authors = ", ".join(names[:limit]) + ", et al."
    # Write the year, or n.d. for an unknown year, and the title without a final period.
    year = "%d" % record["year"] if record["year"] else "n.d."
    line = "%s (%s). %s." % (authors, year, record["title"].rstrip("."))
    # Collect the venue, the volume with its issue, and the pages.
    source = record["venue"]
    if record["volume"]:
        source += ", " + record["volume"]
        # Put the issue in parentheses after the volume.
        if record["issue"]:
            source += "(" + record["issue"] + ")"
    # Add the page range with a hyphen.
    if _pageRange(record, "-"):
        source += ", " + _pageRange(record, "-")
    # Add the source, where there is one, as its own sentence.
    if source:
        line += " " + source.lstrip(", ") + "."
    if record["doi"]:
        # Add the DOI address after the reference.
        line += " https://doi.org/" + record["doi"]
    return line


def _writeText(path, text, prefix=b""):
    """_writeText: write a text to a file in UTF-8 with line feeds.

    Inputs: path (str); text (str); prefix (bytes) written first.
    Outputs: none.
    Equations: none.
    """
    with open(path, "wb") as handle:
        handle.write(prefix + text.encode("utf-8"))


def _bibtex(records):
    """_bibtex: return the BibTeX text of a set of records.

    Inputs: records (list of dict).
    Outputs: str, one entry per record followed by an empty line.
    Equations: none.
    """
    entries = []
    for record, key in zip(records, _bibKeys(records)):
        # Choose the entry type and the name of the venue field.
        entryType, venueField = BIBTEX_TYPES.get(record["type"], ("misc", "howpublished"))
        # Open the entry and collect the author names.
        lines = ["@%s{%s," % (entryType, key)]
        names = []
        for author in record["authors"]:
            # Write each author as "family, given".
            last, first = _splitName(author)
            names.append(_texEscape(last) + ", " + _texEscape(first) if first else _texEscape(last))
        # Join the authors with the word and, then write the title.
        if names:
            lines.append("  author = {%s}," % " and ".join(names))
        lines.append("  title = {{%s}}," % _texEscape(record["title"]))
        # Add each field that is not empty.
        if record["year"]:
            lines.append("  year = {%d}," % record["year"])
        if record["venue"]:
            # Write the venue under the field name of the entry type.
            lines.append("  %s = {%s}," % (venueField, _texEscape(record["venue"])))
        if record["volume"]:
            # Write the volume.
            lines.append("  volume = {%s}," % record["volume"])
        if record["issue"]:
            # Write the issue as the BibTeX field number.
            lines.append("  number = {%s}," % record["issue"])
        if _pageRange(record, "--"):
            # Write the page range with a double hyphen.
            lines.append("  pages = {%s}," % _pageRange(record, "--"))
        if record["doi"]:
            # Write the DOI without an address prefix.
            lines.append("  doi = {%s}," % record["doi"])
        entries.append("\n".join(lines) + "\n}\n\n")
    return "".join(entries)


def _ris(records):
    """_ris: return the RIS text of a set of records.

    Inputs: records (list of dict).
    Outputs: str, one entry per record followed by an empty line.
    Equations: none.
    """
    entries = []
    for record in records:
        lines = ["TY  - " + RIS_TYPES.get(record["type"], "GEN")]
        # Write one AU line per author.
        for author in record["authors"]:
            last, first = _splitName(author)
            lines.append("AU  - " + (last + ", " + first if first else last))
        # Write the title and the year.
        lines.append("TI  - " + record["title"])
        if record["year"]:
            lines.append("PY  - %d" % record["year"])
        # Add each field that is not empty.
        for tag, field in RIS_FIELDS:
            if record[field]:
                lines.append("%s  - %s" % (tag, record[field]))
        # Write the abstract and the DOI with its address.
        if record["abstract"]:
            lines.append("AB  - " + record["abstract"])
        if record["doi"]:
            # Write the DOI.
            lines.append("DO  - " + record["doi"])
            # Write the DOI address as the link of the entry.
            lines.append("UR  - https://doi.org/" + record["doi"])
        entries.append("\n".join(lines) + "\nER  - \n\n")
    return "".join(entries)


def _csvField(value):
    """_csvField: return one value as a CSV field.

    Inputs: value, a str, int, bool or list of str.
    Outputs: str. A list is joined with "; ". A bool is true or false. A
        field with a comma, a double quote or a line break is put in double
        quotes, with each double quote doubled.
    Equations: none.
    """
    # Convert the value to text.
    if isinstance(value, list):
        text = "; ".join(value)
    # Write a logical value as the word true or false.
    elif isinstance(value, bool):
        text = "true" if value else "false"
    else:
        text = str(value)
    # Quote a field that has a separator, a quote or a line break.
    if re.search(r'[,"\r\n]', text):
        text = '"' + text.replace('"', '""') + '"'
    return text


def _csv(records):
    """_csv: return the CSV text of a set of records.

    Inputs: records (list of dict).
    Outputs: str, a header line and one line per record, with the columns
        that shared/record_fields.csv marks with inCsv true.
    Equations: none.
    """
    columns = [row["name"] for row in _readSharedCsv("record_fields.csv") if row["inCsv"] == "true"]
    lines = [",".join(columns)]
    for record in records:
        # Write the fields of one record as one line.
        lines.append(",".join(_csvField(record[column]) for column in columns))
    return "\n".join(lines) + "\n"


def _manifest(records, search, metrics, P, language):
    """_manifest: return the manifest of an export as a dict.

    Inputs: records (list of dict); search (dict), the description of the
        search; metrics (dict); P, the parameter dict; language (str),
        "Python" or "MATLAB".
    Outputs: dict with the tool name and version, the UTC time, the source,
        the search, the record counts, the metrics, the field descriptions
        and the guidance for models.
    Equations: none.
    """
    # Read the field descriptions and the guidance lines from the shared folder.
    fields = {row["name"]: row["description"] for row in _readSharedCsv("record_fields.csv")}
    guidance = (_sharedFolder() / "model_guidance.txt").read_text(encoding="utf-8").splitlines()
    return {
        "tool": "OpenAlexResearchAssistant %s (%s)" % (P["package"]["version"], language),
        "generated_at_utc": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "source": "OpenAlex (https://openalex.org), data licensed CC0",
        "search": search,
        "record_count": len(records),
        "records_with_abstract": sum(1 for r in records if r["has_abstract"]),
        "metrics_note": "Metrics describe only the retrieved records, not the full record of an author.",
        "metrics": metrics,
        "files_note": "The .jsonl file has one JSON record per line with the fields below.",
        "fields": fields,
        "guidance_for_models": guidance,
    }


def exportRecords(records, base, search, metrics, P, verbose=True):
    """exportRecords: write the six export files of a set of records.

    Purpose: Write the records for reference managers, for spreadsheets and
        for an AI model. Defined in Section 3 of the design proposal.
    Inputs: records (list of dict); base (str), the path of the files
        without extension; search (dict), the description of the search;
        metrics (dict) from computeMetrics; P, the parameter dict; verbose
        (bool), true to print the names of the files, default True.
    Outputs: none. Writes <base>.jsonl, <base>.bib, <base>.ris, <base>.csv,
        <base>_refs.txt and <base>.manifest.json in UTF-8.
    Equations: none.
    Simplifications: every record type without a BibTeX or RIS counterpart
        is written as misc or GEN.
    Random draw order: no random numbers are used.
    Input checks: none.
    Covering tests: tests/test_search.py.
    """
    # Write one JSON record per line.
    _writeText(base + ".jsonl", "".join(json.dumps(r, ensure_ascii=False) + "\n" for r in records))
    # Write the two reference-manager files.
    _writeText(base + ".bib", _bibtex(records))
    _writeText(base + ".ris", _ris(records))
    # Write the table after the byte order mark, P["export"]["csvBom"] in bytes.
    _writeText(base + ".csv", _csv(records), bytes(P["export"]["csvBom"]))
    # Write the reference list, one reference and an empty line per record.
    _writeText(base + "_refs.txt", "".join(formatReference(r, P) + "\n\n" for r in records))
    # Write the manifest with the search, the counts and the field descriptions.
    manifest = _manifest(records, search, metrics, P, "Python")
    _writeText(base + ".manifest.json", json.dumps(manifest, indent=2, ensure_ascii=False) + "\n")
    # Print the names of the files.
    if verbose:
        print("Wrote %s.jsonl .bib .ris .csv _refs.txt .manifest.json" % base)
