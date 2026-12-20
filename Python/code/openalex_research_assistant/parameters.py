"""parameters: read, check and list the shared parameter table.

Every number and setting of OpenAlexResearchAssistant is a row of
shared/parameters.csv. The MATLAB functions defaultParameters,
validateParameters and parameterTable read the same file and have the same
names, outputs and error messages.
"""
import csv
from pathlib import Path


def _sharedFolder():
    """_sharedFolder: return the location of the shared folder.

    Inputs: none.
    Outputs: pathlib.Path of the folder shared by MATLAB and Python.
    Equations: none.
    """
    # Find the project folder from the location of this file.
    projectFolder = Path(__file__).resolve().parents[3]
    return projectFolder / "shared"


def _readSharedCsv(name):
    """_readSharedCsv: read one CSV file of the shared folder.

    Inputs: name (str), the file name, for example "parameters.csv".
    Outputs: list of dict, one per row, with the column names as keys and
        text values.
    Equations: none.
    """
    # Read every row of the file as text.
    with open(_sharedFolder() / name, newline="", encoding="utf-8") as handle:
        return list(csv.DictReader(handle))


def _parseValue(text, rule):
    """_parseValue: convert the text of a default into a value.

    Inputs: text (str), the default column of one row; rule (str), the rule
        column of the same row.
    Outputs: None for an empty text; a number for a range rule; a list of
        numbers for a list rule; the text itself for an options or any rule.
    Equations: none.
    """
    # Take the first word of the rule as its kind.
    kind = rule.split()[0]
    # Return the text unchanged for a rule that holds text.
    if kind in ("options", "any"):
        return text
    # Return None for an unset numeric value.
    if text == "":
        return None
    # Convert each word to a number, as an integer where the value is whole.
    numbers = [float(word) for word in text.split()]
    numbers = [int(v) if v.is_integer() else v for v in numbers]
    # Return a list for a list rule and a scalar for a range rule.
    return numbers if kind == "list" else numbers[0]


def parameterTable():
    """parameterTable: return the rows of the shared parameter table.

    Purpose: Read shared/parameters.csv and return one row per parameter, for
        display in a Live Script appendix and for the parameter documents.
        Defined in Section 4 of the design proposal.
    Inputs: none.
    Outputs: list of dict, one per row, with the text fields path, default,
        unit, rule, class, source, tryThis and description.
    Equations: none.
    Simplifications: the table is read again at every call.
    Random draw order: no random numbers are used.
    Input checks: none.
    Covering tests: tests/test_parameters.py.
    """
    # Read every row of the table as text.
    return _readSharedCsv("parameters.csv")


def defaultParameters():
    """defaultParameters: return the default value of every parameter.

    Purpose: Build the parameter structure P that every function of the
        package receives, so that no number is written into the code.
        Defined in Section 4 of the design proposal.
    Inputs: none.
    Outputs: P, a dict of groups. P[group][name] is the default value, with
        the unit of the table. P["meta"][group][name] is a dict with the
        fields unit, rule, class, source, tryThis and description.
    Equations: none.
    Simplifications: a path has two parts, group.name.
    Random draw order: no random numbers are used.
    Input checks: none.
    Covering tests: tests/test_parameters.py.
    """
    P = {"meta": {}}
    for row in parameterTable():
        # Split the path into its group and its name.
        group, name = row["path"].split(".")
        # Store the converted default value.
        P.setdefault(group, {})[name] = _parseValue(row["default"], row["rule"])
        # Store the remaining columns as the description of the parameter.
        meta = {key: row[key] for key in row if key not in ("path", "default")}
        P["meta"].setdefault(group, {})[name] = meta
    return P


def validateParameters(P):
    """validateParameters: check every parameter against its rule.

    Purpose: Stop a run that has an invalid parameter, with a message that
        has the path, the value, the unit and the valid choices. Defined in
        Section 4 of the design proposal.
    Inputs: P, the dict returned by defaultParameters, possibly changed by
        the user.
    Outputs: P, unchanged.
    Equations: a value v with the rule "range lo hi" or "list lo hi" is valid
        when lo <= v <= hi for every element of v.
    Simplifications: a text value with the rule "any" is not checked.
    Random draw order: no random numbers are used.
    Input checks: ValueError with one of these messages.
        "Parameter <path> is not in the parameter table."
        "Parameter <path> is missing."
        "Parameter <path> must be a number in <unit>."
        "Parameter <path> = <v> <unit> is outside the valid range <lo> to <hi>."
        "Parameter <path> = <v> is not one of: <options>."
    Covering tests: tests/test_parameters.py.
    """
    # Read the table and index its rows by path.
    rows = {row["path"]: row for row in parameterTable()}
    for group in P:
        # Reject a parameter that the table does not have.
        for name in P[group] if group != "meta" else ():
            if group + "." + name not in rows:
                raise ValueError("Parameter %s.%s is not in the parameter table." % (group, name))
    # Check the value of each row of the table.
    for path, row in rows.items():
        # Split the path of the row into its group and its name.
        group, name = path.split(".")
        # Reject a table row that P does not have.
        if name not in P.get(group, {}):
            raise ValueError("Parameter %s is missing." % path)
        # Take the value and the words of its rule.
        value = P[group][name]
        words = row["rule"].split()
        kind = words[0]
        # Check a number against the limits of its rule.
        if kind in ("range", "list"):
            # Accept an unset value only where the default is unset.
            if value is None and row["default"] == "":
                continue
            # Collect the elements to check.
            values = value if isinstance(value, list) else [value]
            # Read the limits of the rule.
            low, high = float(words[1]), float(words[2])
            for v in values:
                # Reject a value that is not a number.
                if isinstance(v, bool) or not isinstance(v, (int, float)):
                    raise ValueError("Parameter %s must be a number in %s." % (path, row["unit"]))
                # Reject a value outside the range of the rule.
                if not low <= v <= high:
                    raise ValueError("Parameter %s = %g %s is outside the valid range %g to %g."
                                     % (path, v, row["unit"], low, high))
        elif kind == "options" and value not in words[1:]:
            # Reject a text value that is not among the options.
            raise ValueError("Parameter %s = %s is not one of: %s."
                             % (path, value, ", ".join(words[1:])))
    return P
