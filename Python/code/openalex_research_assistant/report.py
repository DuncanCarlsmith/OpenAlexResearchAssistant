"""report: convert a Markdown file to an HTML page.

The MATLAB file MATLAB/code/openAlexReport.m has the same steps and writes
the same HTML, byte for byte.
"""
import os
import re
from pathlib import Path

from .parameters import _sharedFolder, defaultParameters, validateParameters
from .search import OpenAlexError

# Take one inline element out before the rest of a line is escaped. The
# element is a code span, a reference anchor, a link, an address in angle
# brackets, or an escaped punctuation mark.
# Use the ASCII classes \s, \d and \w in every pattern, as MATLAB does.
TOKEN = (r'`[^`]+`|<a id="[A-Za-z0-9_-]+"></a>|\[(?:\\[^\n]|[^\]\\])*\]\((?:<[^>\n]*>|[^)\s]*)\)'
         r'|<https?://[^>\s]+>|\\[!-/:-@\[-`{-~]')
LINK = r'^\[((?:\\[^\n]|[^\]\\])*)\]\(<?([^\n]*?)>?\)$'
WHITE = " \t\n\r\f\v"
ITEM = r'^(\s*)([-*+]|\d+[.)])\s+(.*)$'
RULE = r'^\s*(-{3,}|\*{3,}|_{3,})\s*$'
DIVIDER = r'^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$'
SAFE_STARTS = ("http://", "https://", "mailto:", "#")


def _escapeHtml(text):
    """_escapeHtml: replace the characters that have a meaning in HTML.

    Inputs: text (str).
    Outputs: str, with &, <, > and the double quote written as entities.
    Equations: none.
    """
    return text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;")


def _emphasis(text):
    """_emphasis: convert Markdown bold and italic marks in escaped text.

    Inputs: text (str), already escaped for HTML.
    Outputs: str, with **x** as <strong>x</strong> and *x* as <em>x</em>.
    Equations: none.
    """
    text = re.sub(r"\*\*([^\n]+?)\*\*", r"<strong>\1</strong>", text, flags=re.ASCII)
    return re.sub(r"\*([^*\s](?:[^*]*[^*\s])?)\*", r"<em>\1</em>", text, flags=re.ASCII)


def _inline(text):
    """_inline: convert the Markdown of one run of text to HTML.

    Inputs: text (str), Markdown without block structure.
    Outputs: str, HTML. Code spans, reference anchors, links, addresses in
        angle brackets and escaped punctuation marks are converted first.
        The text between them is escaped, then bold and italic marks are
        converted.
    Equations: a link is written as a link where its target starts with
        http://, https://, mailto: or #. Otherwise only its label is written.
        A space in a target is written as %20.
    """
    pieces = []
    position = 0
    # Convert each inline element and the plain text before it.
    for match in re.finditer(TOKEN, text, flags=re.ASCII):
        pieces.append(_emphasis(_escapeHtml(text[position:match.start()])))
        token = match.group(0)
        # Move the position to the character after the element.
        position = match.end()
        if token.startswith("`"):
            # Write a code span without further conversion.
            pieces.append("<code>" + _escapeHtml(token[1:-1]) + "</code>")
        elif token.startswith("<a id="):
            # Keep a reference anchor as it is.
            pieces.append(token)
        elif token.startswith("["):
            # Split a link into its label and its target.
            label, target = re.match(LINK, token, flags=re.ASCII).groups()
            if target.startswith(SAFE_STARTS):
                # Write a space in the target as a percent code.
                target = _escapeHtml(target.replace(" ", "%20"))
                pieces.append('<a href="' + target + '">' + _inline(label) + "</a>")
            else:
                # Write the label alone where the target is not a web, mail or page address.
                pieces.append(_inline(label))
        elif token.startswith("<"):
            # Write an address in angle brackets as a link to itself.
            address = _escapeHtml(token[1:-1])
            pieces.append('<a href="' + address + '">' + address + "</a>")
        else:
            # Write an escaped punctuation mark without its backslash.
            pieces.append(_escapeHtml(token[1:]))
    # Convert the plain text after the last element.
    pieces.append(_emphasis(_escapeHtml(text[position:])))
    return "".join(pieces)


def _cells(line):
    """_cells: split one line of a Markdown table into its cells.

    Inputs: line (str).
    Outputs: list of str, the cell texts without surrounding spaces.
    Equations: none.
    """
    line = line.strip(WHITE)
    # Remove the bar at the start and at the end.
    if line.startswith("|"):
        line = line[1:]
    if line.endswith("|"):
        # Remove the bar at the end.
        line = line[:-1]
    return [cell.strip(WHITE) for cell in line.split("|")]


def _closeItem(out, state):
    """_closeItem: write the text of the open list item.

    Inputs: out (list of str), the HTML lines; state (dict), the open blocks.
    Outputs: none. The line of the item is added to out, and the item lines
        of state are removed.
    Equations: none.
    """
    if state["item"]:
        out.append("<li>" + _inline(" ".join(state["item"])))
        state["item"] = []


def _endItem(out):
    """_endItem: close the last written list item.

    Inputs: out (list of str), the HTML lines.
    Outputs: none. The closing tag is added on the line of the item, or on
        its own line where a list follows the item text.
    Equations: none.
    """
    if out[-1].startswith("<li>"):
        out[-1] += "</li>"
    else:
        out.append("</li>")


def _closeLists(out, state, depth):
    """_closeLists: close the lists that are deeper than a depth.

    Inputs: out (list of str); state (dict); depth (int), the number of
        lists that stay open.
    Outputs: none. The closing lines are added to out, and the lists are
        removed from state.
    Equations: none.
    """
    _closeItem(out, state)
    while len(state["lists"]) > depth:
        # End the last item and its list.
        _endItem(out)
        out.append("</" + state["lists"].pop() + ">")


def _flushBlocks(out, state):
    """_flushBlocks: write the open paragraph, block quote and lists.

    Inputs: out (list of str); state (dict).
    Outputs: none. The lines of the open blocks are added to out, and state
        has no open blocks afterwards.
    Equations: none.
    """
    if state["paragraph"]:
        out.append("<p>" + _inline("\n".join(state["paragraph"])) + "</p>")
        state["paragraph"] = []
    # Test for an open block quote.
    if state["quote"]:
        # Write the lines of a block quote in one paragraph with line breaks.
        out.append("<blockquote>")
        out.append("<p>" + "<br>\n".join(_inline(line) for line in state["quote"]) + "</p>")
        out.append("</blockquote>")
        # Empty the block quote.
        state["quote"] = []
    _closeLists(out, state, 0)


def _markdownToHtml(markdown, P):
    """_markdownToHtml: convert Markdown text to the lines of an HTML body.

    Inputs: markdown (str); P (dict), the parameters.
    Outputs: list of str, HTML lines. Headings, paragraphs, block quotes,
        nested lists with bullets or numbers, fenced code, tables and rules
        are converted.
    Equations: the depth of a list item is the whole number of pairs of
        spaces before its mark, at most one more than the depth of the item
        before it. A tab at the start of a line counts as report.tabWidth
        spaces.
    """
    out = []
    state = {"paragraph": [], "quote": [], "lists": [], "item": [], "code": None}
    lines = markdown.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    # Start at the first line.
    number = 0
    # Convert the text line by line.
    while number < len(lines):
        line = lines[number]
        number += 1
        # Find whether the line is a fence.
        fence = line.strip(WHITE).startswith("```")
        if state["code"] is not None:
            # Collect the lines of fenced code until the closing fence.
            if fence:
                out.append("<pre><code>" + _escapeHtml("\n".join(state["code"])) + "</code></pre>")
                state["code"] = None
            else:
                # Keep the line as code.
                state["code"].append(line)
            continue
        if fence:
            # Start fenced code.
            _flushBlocks(out, state)
            state["code"] = []
            continue
        if not line.strip(WHITE):
            # End the open blocks at an empty line.
            _flushBlocks(out, state)
            continue
        heading = re.match(r"^(#+)\s+(.*?)\s*#*\s*$", line, flags=re.ASCII)
        if heading and len(heading.group(1)) <= P["report"]["headingLevels"]:
            # Write a heading at the level given by the number of marks.
            _flushBlocks(out, state)
            level = len(heading.group(1))
            out.append("<h%d>%s</h%d>" % (level, _inline(heading.group(2)), level))
            continue
        # Test for a rule.
        if re.match(RULE, line, flags=re.ASCII):
            # Write a rule.
            _flushBlocks(out, state)
            out.append("<hr>")
            continue
        if line.startswith(">"):
            # Collect a line of a block quote without its mark.
            if not state["quote"]:
                _flushBlocks(out, state)
            state["quote"].append(re.sub(r"^>\s?", "", line, flags=re.ASCII))
            continue
        # Test for a list item.
        item = re.match(ITEM, line, flags=re.ASCII)
        if item:
            # End an open paragraph or block quote before a list item.
            if state["paragraph"] or state["quote"]:
                _flushBlocks(out, state)
            # Find the depth and the kind of the list item.
            indent = len(item.group(1).replace("\t", " " * P["report"]["tabWidth"]))
            depth = min(indent // 2, len(state["lists"]))
            tag = "ul" if item.group(2) in "-*+" else "ol"
            # Close the lists that are deeper than this item.
            _closeLists(out, state, depth + 1)
            if len(state["lists"]) == depth + 1 and state["lists"][-1] != tag:
                # Replace a list of the other kind at the same depth.
                _closeLists(out, state, depth)
            if len(state["lists"]) == depth + 1:
                # End the item before this one in the same list.
                _endItem(out)
            else:
                # Open a list.
                out.append("<" + tag + ">")
                state["lists"].append(tag)
            state["item"] = [item.groups()[-1]]
            continue
        # Test for the heading line of a table that a divider line follows.
        if "|" in line and number < len(lines) and re.match(DIVIDER, lines[number], flags=re.ASCII) and "-" in lines[number]:
            # Write a table from its heading line and the lines that follow the divider.
            _flushBlocks(out, state)
            out.append("<table>")
            out.append("<thead><tr>" + "".join("<th>" + _inline(c) + "</th>" for c in _cells(line)) + "</tr></thead>")
            # Start the body of the table and skip the divider line.
            out.append("<tbody>")
            number += 1
            while number < len(lines) and "|" in lines[number]:
                # Write one row of the table.
                out.append("<tr>" + "".join("<td>" + _inline(c) + "</td>" for c in _cells(lines[number])) + "</tr>")
                number += 1
            out.append("</tbody>")
            # End the table.
            out.append("</table>")
            continue
        if state["item"]:
            # Add a following line to the open list item.
            state["item"].append(line.strip(WHITE))
            continue
        if state["quote"] or state["lists"]:
            _flushBlocks(out, state)
        # Add the line to the open paragraph.
        state["paragraph"].append(line.strip(WHITE))
    # Write fenced code that has no closing fence, then the open blocks.
    if state["code"] is not None:
        out.append("<pre><code>" + _escapeHtml("\n".join(state["code"])) + "</code></pre>")
    _flushBlocks(out, state)
    return out


def _titleOf(bodyLines, fallback):
    """_titleOf: return the text of the first top-level heading.

    Inputs: bodyLines (list of str), HTML lines; fallback (str).
    Outputs: str, the heading without tags, still escaped for HTML, or the
        escaped fallback where no line is a top-level heading.
    Equations: none.
    """
    for line in bodyLines:
        if line.startswith("<h1>"):
            return re.sub(r"<[^>]*>", "", line)
    return _escapeHtml(fallback)


def openAlexReport(file, title="", output="", parameters=None, verbose=True):
    """openAlexReport: write a Markdown file as an HTML page.

    Purpose: Give the synthesis written by openAlexAnalyze, or any Markdown
        file of the same kind, as a page that opens in any browser, with
        each citation as a link to its reference and each reference as a
        link to the work. The page is written by this function alone,
        without a model and without another program. A browser prints the
        page to PDF. Defined in Section 3 of the design proposal, Stage S3,
        and changed by decision D23.
    Inputs: file (str), the path of a Markdown file; title (str), the title
        of the page, by default the first top-level heading, then the file
        name; output (str), the base path of the output file, by default
        the input path without its ending; parameters, a parameter dict, by
        default defaultParameters(); verbose (bool), default True.
    Outputs: dict with html (str, the path of the HTML file).
    Equations: see _markdownToHtml and _inline.
    Simplifications: the Markdown forms converted are those of a synthesis
        and a few more (see _markdownToHtml). Bold and italic marks are not
        converted across a link or a code span. Underscores are not marks.
        Raw HTML is shown as text, except the reference anchors of a
        synthesis. No PDF file is written. A relative output path is joined
        to the current folder and its '..' parts are removed, which the
        MATLAB function keeps.
    Random draw order: no random numbers are used.
    Input checks: OpenAlexError with the message
        "Markdown file not found: <file>". The parameter messages of
        validateParameters also apply.
    Covering tests: tests/test_report.py.
    """
    # Start from the parameter table and check it.
    P = parameters if parameters is not None else defaultParameters()
    validateParameters(P)
    log = print if verbose else (lambda line: None)
    # Stop where the input file does not exist.
    source = Path(file)
    if not source.is_file():
        raise OpenAlexError("Markdown file not found: %s" % file)
    # Convert the Markdown text to the lines of the page body.
    body = _markdownToHtml(source.read_text(encoding="utf-8"), P)
    pageTitle = _escapeHtml(title) if title else _titleOf(body, source.stem)
    style = (_sharedFolder() / "report_style.css").read_text(encoding="utf-8").strip()
    # Write the page with its head, the style and the body.
    page = ["<!DOCTYPE html>", '<html lang="en">', "<head>", '<meta charset="utf-8">',
            '<meta name="viewport" content="width=device-width, initial-scale=1">',
            '<meta name="generator" content="OpenAlexResearchAssistant %s">' % P["package"]["version"],
            "<title>%s</title>" % pageTitle, "<style>", style, "</style>", "</head>", "<body>", "<main>"]
    page += body + ["</main>", "</body>", "</html>"]
    base = output if output else str(source.with_suffix(""))
    # Write the page to the HTML file.
    htmlPath = os.path.abspath(base + ".html")
    Path(htmlPath).write_text("\n".join(page) + "\n", encoding="utf-8", newline="\n")
    log("Wrote %s" % htmlPath)
    return {"html": htmlPath}
