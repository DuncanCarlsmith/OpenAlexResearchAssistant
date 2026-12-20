"""keys: find an API key without writing it into the package.

The MATLAB file MATLAB/code/private/findKey.m has the same steps.
"""
import os
import re

from .parameters import _readSharedCsv, _sharedFolder


def findKey(name):
    """findKey: return an API key from the environment or from the keys folder.

    Purpose: Keep API keys outside the project folder, so that a key cannot
        enter the zip file or the repository, and accept the forms in which
        users commonly store a key: the key alone, the key in quotes, or a
        line NAME=key with or without quotes.
    Inputs: name (str), the name of an environment variable, for example
        OPENALEX_API_KEY.
    Outputs: str, the value of the environment variable; where that is not
        set, the first line of the file <name>.txt in the folder keys beside
        the project folder; an empty text where neither exists. A leading
        "NAME=" or "export NAME=" is removed, and so are quotes (straight or
        curly) and spaces around the key.
    Equations: none.
    Simplifications: a key is taken to consist of letters, digits, and the
        characters - _ . : + / = ~, which covers the keys of OpenAlex,
        Anthropic and OpenAI.
    Random draw order: no random numbers are used.
    Input checks: "The key under the name <name> (<place>) holds a character
        that a key cannot have, at position <n> after quotes and a leading
        NAME= were removed. Store the key alone on one line." The key is not
        part of the message.
    Covering tests: tests/test_keys.py, for a key in an environment variable
        and for the removal of a name and of quotes and the refusal of a
        stored text. The branch
        that reads the key file has no test, because the folder keys beside
        the project folder can hold the keys of the user, which a test must
        not read or change.
    """
    # Take the key from the environment where it is set.
    place = "environment variable"
    text = os.environ.get(name, "").strip()
    if not text:
        # Read the first line of the key file beside the project folder.
        place = "key file"
        path = _sharedFolder().parents[1] / "keys" / (name + ".txt")
        # Take the first line of the file where the file exists.
        if path.is_file():
            lines = path.read_text(encoding="utf-8").strip().splitlines()
            text = lines[0].strip() if lines else ""
    # Remove a leading "NAME=" or "export NAME=".
    key = re.sub(r"^(export\s+)?[A-Za-z_][A-Za-z0-9_]*\s*=\s*", "", text)
    # Remove quotes, spaces and any other character that cannot start or end a key.
    key = re.sub(r"^[^A-Za-z0-9_\-]+|[^A-Za-z0-9_\-.:+/=~]+$", "", key)
    # Stop where a character inside the key cannot be part of a key, without showing the key.
    bad = re.search(r"[^A-Za-z0-9_\-.:+/=~]", key)
    if bad:
        raise ValueError("The key under the name %s (%s) holds a character that a key cannot have, at position %d "
                         "after quotes and a leading NAME= were removed. Store the key alone on one line."
                         % (name, place, bad.start() + 1))
    return key


def openAlexKeyStatus(names=None):
    """openAlexKeyStatus: report which API keys the package can find, without the keys.

    Purpose: Let a user or a script learn before a live run whether a key is
        available, and from where it is read, without a key being returned,
        printed or stored. Requested by Duncan Carlsmith on 20 December 2026.
    Inputs: names (list of str, optional), the names of the environment
        variables to look for. By default OPENALEX_API_KEY, ANTHROPIC_API_KEY
        and OPENAI_API_KEY.
    Outputs: list of dict, one per name, with the keys name (str), found
        (bool) and source (str). The source is "environment variable",
        "key file" (the file <name>.txt in the folder keys beside the project
        folder) or "not found". The words ", not usable" follow where the key
        holds a character that a key cannot have, and found is then false. No
        value holds a key or a part of a key.
    Equations: none.
    Simplifications: a key is found where its text is not empty. The function
        sends no request, so a wrong or expired key is reported as found.
    Random draw order: no random numbers are used.
    Input checks: ValueError "names must be a list of texts." The MATLAB
        function has the message "names must be a cell array of character
        vectors.", because the types of the two languages differ.
    Covering tests: tests/test_keys.py.
    """
    # Use the three names of the package where none is given.
    if names is None:
        names = ["OPENALEX_API_KEY", "ANTHROPIC_API_KEY", "OPENAI_API_KEY"]
    # Stop on an input that is not a list of names.
    if isinstance(names, str) or not all(isinstance(name, str) for name in names):
        raise ValueError("names must be a list of texts.")
    # Start with an empty list.
    status = []
    for name in names:
        try:
            # Look for the key as findKey does, in the environment and then in the key file.
            key = findKey(name)
            usable = True
        except ValueError:
            # Note a key that findKey refuses because of a character that a key cannot have.
            key = "x"
            usable = False
        # Name the place in which the key was found.
        if not key:
            source = "not found"
        # Name the environment as the source where the variable is set.
        elif os.environ.get(name, "").strip():
            source = "environment variable"
        else:
            # Name the key file as the source where the environment has none.
            source = "key file"
        # Mark a key that cannot be used.
        if not usable:
            source += ", not usable"
        # Record the name, the result and the source, and never the key.
        status.append({"name": name, "found": usable and bool(key), "source": source})
    return status


def openAlexModels():
    """openAlexModels: return the list of model names kept in shared/models.csv.

    Purpose: Give a user a list of model names to choose from, which the user
        extends with a text editor when a provider changes its models. The
        list is for display. The functions of the package accept any model
        name and do not test a name against the list. Requested by Duncan
        Carlsmith on 20 December 2026.
    Inputs: none.
    Outputs: list of dict, one per row, with the text values provider
        (anthropic or openai), model (the name as the provider writes it) and
        note.
    Equations: none.
    Simplifications: a name in the list is not tested with the provider, so a
        listed model can be withdrawn or unavailable to the key of a user. A
        note holds no comma.
    Random draw order: no random numbers are used.
    Input checks: none.
    Covering tests: tests/test_keys.py.
    """
    # Read every row of the shared file as text.
    return _readSharedCsv("models.csv")

