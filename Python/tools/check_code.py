"""check_code: the standards, parameter and path checks for both languages.

Three checks from carlsmith-code-standards and staged-multiagent-build run on
the MATLAB and Python files of the package.

  standards (K21)  header sections, comment before each step, trailing
                   comments, banned words. Scope: MATLAB/code, Python/code,
                   Python/run_search.py.
  test headers     every function of MATLAB/tests has a comment line directly
                   after its function line, and every function, class and
                   method of Python/tests has a docstring (K2 for tests).
  parameters (B16) no numeric literal except 0, 1 and 2; every parameter path
                   read by the code is a row of shared/parameters.csv; the
                   read-by column of PARAMETERS_*.md is written from the code.
                   Scope: MATLAB/code, Python/code, and the code lines of the
                   Live Script MATLAB/OpenAlexResearchAssistant.m.
  live script      every code line of the Live Script that is not a plot
                   label, a control word or a continuation has a text line
                   directly before it (carlsmith-prose-style rule 32).
  paths (K28)      no absolute path and no bare relative file name.
                   Scope: code, tests and tools of both languages.

Usage: python check_code.py [--strict]
With --strict a table row that no function reads is a violation. Without it
such rows are listed as a note, because early stages read few rows.
The results are printed and written to Python/tests/results/check_results.txt.
"""
import ast
import io
import re
import sys
import tokenize
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
from openalex_research_assistant import defaultParameters, parameterTable  # noqa: E402

FULL_HEADER = ["Purpose:", "Inputs:", "Outputs:", "Equations:", "Simplifications:",
               "Random draw order:", "Input checks:", "Covering tests:"]
HELPER_HEADER = ["Inputs:", "Outputs:", "Equations:"]
BANNED = ["honest", "clean", "you're right", "you are right", "let me be straight",
          "let me be clear", "cheap", "worth using", "nice", "elegant", "the good news",
          "remarkably", "crucially", "importantly", "it turns out", "of course", "simply",
          "the key insight", "delve", "leverage", "robust"]
MATLAB_TRIVIAL = re.compile(r"^(end|else|return|continue|break|try|otherwise|catch\b.*)$")
LIVE_TRIVIAL = re.compile(r"^((xlabel|ylabel|title|legend|function)\b.*|\w+ = \w+_default;)$")
SLASH = "/"
ABSOLUTE = [SLASH + "Users" + SLASH, SLASH + "home" + SLASH, SLASH + "tmp" + SLASH,
            "~" + SLASH, "C:" + "\\"]
FILE_CALLS = re.compile(r"\b(addpath|cd|load|fopen|readtable|readmatrix|fileread)\(\s*'([^']*)'")
NUMBER = re.compile(r"(?<![\w.])\d+(?:\.\d+)?(?:[eE][+-]?\d+)?(?![\w.])")


def splitMatlabLine(line):
    """Return (code, comment, strings) of one MATLAB line."""
    code, strings, i, inString, current = "", [], 0, False, ""
    while i < len(line):
        c = line[i]
        if inString:
            if c == "'" and line[i + 1:i + 2] == "'":
                current += c
                i += 1
            elif c == "'":
                inString = False
                strings.append(current)
                code += "''"
            else:
                current += c
        elif c == "'" and not re.search(r"[\w)\]}'.]$", code):
            inString, current = True, ""
        elif c == "%":
            return code, line[i:], strings
        else:
            code += c
        i += 1
    return code, "", strings


def matlabFunctions(lines):
    """Return a list of (name, firstLine, headerText, bodyLineNumbers)."""
    starts = [k for k, line in enumerate(lines) if line.startswith("function ")]
    functions = []
    for n, start in enumerate(starts):
        stop = starts[n + 1] if n + 1 < len(starts) else len(lines)
        k = start + 1
        while k < stop and lines[k].lstrip().startswith("%"):
            k += 1
        name = re.search(r"(\w+)\s*(\(|$)", lines[start].split("=")[-1]).group(1)
        functions.append((name, start + 1, "\n".join(lines[start + 1:k]), range(k, stop)))
    return functions


def checkComment(text, where, problems):
    """Record a banned word found in one comment."""
    for word in BANNED:
        if re.search(r"\b" + re.escape(word), text.lower()):
            problems.append("%s: banned word '%s' in a comment" % (where, word))


def checkMatlabFile(path, limit, problems, literals, reads):
    """Run the standards and literal checks on one MATLAB code file."""
    rel = path.relative_to(PROJECT).as_posix()
    lines = path.read_text(encoding="utf-8").splitlines()
    private = "private" in path.parts
    for index, (name, first, header, body) in enumerate(matlabFunctions(lines)):
        needed = FULL_HEADER if index == 0 and not private else HELPER_HEADER
        for section in needed:
            if section not in header:
                problems.append("%s:%d: function %s lacks the header section '%s'"
                                % (rel, first, name, section))
        checkComment(header, "%s:%d" % (rel, first), problems)
        run, continued = 0, False
        for k in body:
            code, comment, _ = splitMatlabLine(lines[k])
            stripped = code.strip()
            where = "%s:%d" % (rel, k + 1)
            if comment:
                checkComment(comment, where, problems)
            if not stripped:
                run = 0 if comment else run
                continue
            if comment and not comment.startswith("%#ok") and "P." not in code:
                problems.append("%s: trailing comment after code" % where)
            for match in NUMBER.findall(re.sub(r"\w\{\d+\}", "", code)):
                if match not in ("0", "1", "2"):
                    literals.append("%s: numeric literal %s" % (where, match))
            for group, field in re.findall(r"\bP\.(\w+)\.(\w+)", code):
                if group != "meta":
                    reads.setdefault(group + "." + field, set()).add(name)
            if not continued and not MATLAB_TRIVIAL.match(stripped):
                run += 1
                if run > limit:
                    problems.append("%s: more than %d code lines without a comment" % (where, limit))
                    run = 0
            continued = stripped.endswith("...")


def checkLiveScript(path, problems, literals, reads):
    """Run the literal, parameter and text-line checks on the code lines of the Live Script.

    Inputs: path, the Live Script file; problems, literals, the lists that
    receive violations; reads, the dictionary from parameter path to readers.
    Outputs: none; the lists and the dictionary are extended in place.
    """
    rel = path.relative_to(PROJECT).as_posix()
    lines = path.read_text(encoding="utf-8").splitlines()
    previousText, continued = False, False
    for k, line in enumerate(lines):
        # Stop at the appendix block, which holds no code.
        if line.startswith("%[appendix]"):
            break
        # Remember a text line and go on to the next line.
        if line.lstrip().startswith("%["):
            previousText = True
            continue
        code, _, _ = splitMatlabLine(line)
        stripped = code.strip()
        where = "%s:%d" % (rel, k + 1)
        if not stripped:
            continue
        # Report every number other than 0, 1 and 2.
        for match in NUMBER.findall(re.sub(r"\w\{\d+\}", "", code)):
            if match not in ("0", "1", "2"):
                literals.append("%s: numeric literal %s" % (where, match))
        # Record the parameter rows that the line reads.
        for group, field in re.findall(r"\bP\.(\w+)\.(\w+)", code):
            if group != "meta":
                reads.setdefault(group + "." + field, set()).add("the Live Script")
        # Report a code line without a text line directly before it.
        trivial = MATLAB_TRIVIAL.match(stripped) or LIVE_TRIVIAL.match(stripped)
        if not continued and not trivial and not previousText:
            problems.append("%s: code line without a text line before it" % where)
        previousText = False
        continued = stripped.endswith("...")


def checkPythonFile(path, limit, problems, literals, reads):
    """Run the standards and literal checks on one Python code file."""
    rel = path.relative_to(PROJECT).as_posix()
    source = path.read_text(encoding="utf-8")
    tree = ast.parse(source)
    commentLines, strings = set(), set()
    for token in tokenize.generate_tokens(io.StringIO(source).readline):
        if token.type == tokenize.COMMENT:
            checkComment(token.string, "%s:%d" % (rel, token.start[0]), problems)
            if token.line.strip().startswith("#"):
                commentLines.add(token.start[0])
            elif "noqa" not in token.string and 'P["' not in token.line:
                problems.append("%s:%d: trailing comment after code" % (rel, token.start[0]))
        elif token.type == tokenize.NUMBER and token.string not in ("0", "1", "2"):
            if not re.search(r"\[\s*$", token.line[:token.start[1]]):
                literals.append("%s:%d: numeric literal %s" % (rel, token.start[0], token.string))
    for node in [n for n in ast.walk(tree) if isinstance(n, ast.FunctionDef)]:
        doc = ast.get_docstring(node) or ""
        needed = HELPER_HEADER if node.name.startswith("_") else FULL_HEADER
        for section in needed:
            if section not in doc:
                problems.append("%s:%d: function %s lacks the header section '%s'"
                                % (rel, node.lineno, node.name, section))
        checkComment(doc, "%s:%d" % (rel, node.lineno), problems)
        statements = sorted((s for s in ast.walk(node) if isinstance(s, ast.stmt) and s is not node),
                            key=lambda s: s.lineno)
        run, last = 0, node.lineno
        for s in statements:
            isDoc = isinstance(s, ast.Expr) and isinstance(getattr(s, "value", None), ast.Constant)
            if any(last < line < s.lineno for line in commentLines):
                run = 0
            last = s.lineno
            if isDoc or isinstance(s, (ast.Return, ast.Continue, ast.Break, ast.Pass)):
                continue
            run += 1
            if run > limit:
                problems.append("%s:%d: more than %d code lines without a comment"
                                % (rel, s.lineno, limit))
                run = 0
        for group, field in re.findall(r'P\["(\w+)"\]\["(\w+)"\]', ast.get_source_segment(source, node)):
            if group != "meta":
                reads.setdefault(group + "." + field, set()).add(node.name)


def checkPaths(path, problems):
    """Record absolute paths and bare relative file names in one file."""
    rel = path.relative_to(PROJECT).as_posix()
    for k, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        if path.suffix == ".m":
            code = line.split("%")[0] if line.lstrip().startswith("%") else line
        else:
            code = "" if line.lstrip().startswith("#") else line
        for pattern in ABSOLUTE:
            if pattern in code:
                problems.append("%s:%d: absolute path pattern %s" % (rel, k, pattern))
        for call, name in FILE_CALLS.findall(code if path.suffix == ".m" else ""):
            problems.append("%s:%d: bare file name '%s' passed to %s" % (rel, k, name, call))


def writeParameterDocument(language, reads):
    """Write PARAMETERS_<language>.md with the read-by column."""
    folder = "MATLAB" if language == "matlab" else "Python"
    lines = ["# OpenAlexResearchAssistant parameters, %s" % folder, "",
             "Written by Python/tools/check_code.py from shared/parameters.csv and from the code. "
             "A change belongs in shared/parameters.csv.", "",
             "| path | default | unit | rule | class | Try this | read by | description |",
             "|---|---|---|---|---|---|---|---|"]
    for row in parameterTable():
        readers = ", ".join(sorted(reads.get(row["path"], []))) or "none yet"
        lines.append("| %s | %s | %s | %s | %s | %s | %s | %s |" % (
            row["path"], row["default"], row["unit"], row["rule"], row["class"],
            "yes" if row["tryThis"] == "true" else "no", readers, row["description"]))
    (PROJECT / folder / ("PARAMETERS_%s.md" % language)).write_text("\n".join(lines) + "\n", encoding="utf-8")


def checkTestHeaders(standards):
    """Record every test function without a header line or a docstring."""
    for path in sorted((PROJECT / "MATLAB" / "tests").glob("*.m")):
        lines = path.read_text(encoding="utf-8").split("\n")
        for number, line in enumerate(lines[:-1]):
            # Require a comment line directly after each function line.
            if line.startswith("function ") and not lines[number + 1].lstrip().startswith("%"):
                standards.append("%s:%d: test function without a header line"
                                 % (path.relative_to(PROJECT).as_posix(), number + 1))
    for path in sorted((PROJECT / "Python" / "tests").glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8"))
        for node in ast.walk(tree):
            # Require a docstring for each function, method and class.
            if isinstance(node, (ast.FunctionDef, ast.ClassDef)) and not ast.get_docstring(node):
                standards.append("%s:%d: %s without a docstring"
                                 % (path.relative_to(PROJECT).as_posix(), node.lineno, node.name))


def main():
    """Run the checks, print the results and write the results file."""
    strict = "--strict" in sys.argv
    limit = defaultParameters()["checks"]["maxUncommentedLines"]
    standards, literals, paths, notes = [], [], [], []
    reads = {"matlab": {}, "python": {}}
    for path in sorted((PROJECT / "MATLAB" / "code").rglob("*.m")):
        checkMatlabFile(path, limit, standards, literals, reads["matlab"])
    for path in sorted((PROJECT / "Python" / "code").rglob("*.py")):
        checkPythonFile(path, limit, standards, literals, reads["python"])
    checkPythonFile(PROJECT / "Python" / "run_search.py", limit, standards, literals, reads["python"])
    checkLiveScript(PROJECT / "MATLAB" / "OpenAlexResearchAssistant.m", standards, literals, reads["matlab"])
    checkTestHeaders(standards)
    for folder in ("MATLAB", "Python"):
        for path in sorted((PROJECT / folder).rglob("*")):
            if path.suffix in (".m", ".py") and path.name != "check_code.py":
                checkPaths(path, paths)
    known = {row["path"] for row in parameterTable()}
    for language in reads:
        for path in sorted(set(reads[language]) - known):
            literals.append("%s code reads %s, which is not in the parameter table" % (language, path))
        unread = sorted(known - set(reads[language]))
        (literals if strict else notes).append(
            "%s: %d of %d table rows are read by no function yet" % (language, len(unread), len(known)))
        writeParameterDocument(language, reads[language])
    report = ["OpenAlexResearchAssistant code checks",
              "standards check (K21): %d violation(s)" % len(standards), *standards,
              "parameter check (B16): %d violation(s)" % len(literals), *literals,
              "path check (K28): %d violation(s)" % len(paths), *paths,
              "notes: %d" % len(notes), *notes]
    target = PROJECT / "Python" / "tests" / "results" / "check_results.txt"
    target.write_text("\n".join(report) + "\n", encoding="utf-8")
    print("\n".join(report))
    sys.exit(1 if standards or literals or paths else 0)


if __name__ == "__main__":
    main()
