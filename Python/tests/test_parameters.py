"""test_parameters: tests of the shared parameter table and its access functions.

Kind: verification. The tests compare the code with Section 4 of the design
proposal and with shared/parameters.csv. No test here is anchored outside the
package.
"""
import sys
import unittest
from pathlib import Path

# Find the project folder and make the package importable.
PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))

from openalex_research_assistant import (  # noqa: E402
    defaultParameters, parameterTable, validateParameters)


def defaultsDump(P):
    """Return one line "path=value" per parameter, in table order."""
    lines = []
    for row in parameterTable():
        group, name = row["path"].split(".")
        value = P[group][name]
        # Write numbers with %g and join the elements of a list with spaces.
        if value is None:
            text = ""
        elif isinstance(value, list):
            text = " ".join("%g" % v for v in value)
        elif isinstance(value, str):
            text = value
        else:
            text = "%g" % value
        lines.append(row["path"] + "=" + text)
    return "\n".join(lines) + "\n"


class Parameters(unittest.TestCase):
    """Tests of the parameter table and its access functions."""

    def test_table_has_eight_columns_and_unique_paths(self):
        """Test: table has eight columns and unique paths."""
        rows = parameterTable()
        columns = ["path", "default", "unit", "rule", "class", "source", "tryThis", "description"]
        self.assertEqual(list(rows[0].keys()), columns)
        paths = [row["path"] for row in rows]
        self.assertEqual(len(paths), len(set(paths)))

    def test_defaults_have_the_table_values(self):
        """Test: defaults have the table values."""
        P = defaultParameters()
        self.assertEqual(P["search"]["maxResults"], 100)
        self.assertEqual(P["search"]["pagePause"], 0.15)
        self.assertIsNone(P["search"]["fromYear"])
        self.assertEqual(P["llm"]["retryStatus"], [429, 500, 502, 503, 529])
        self.assertEqual(P["llm"]["provider"], "anthropic")
        self.assertEqual(P["meta"]["search"]["timeout"]["unit"], "s")

    def test_defaults_are_valid(self):
        """Test: defaults are valid."""
        P = defaultParameters()
        self.assertIs(validateParameters(P), P)

    def test_value_outside_range_is_rejected(self):
        """Test: value outside range is rejected."""
        P = defaultParameters()
        P["search"]["pagePause"] = 99
        with self.assertRaises(ValueError) as caught:
            validateParameters(P)
        self.assertEqual(str(caught.exception),
                         "Parameter search.pagePause = 99 s is outside the valid range 0 to 10.")

    def test_text_in_place_of_number_is_rejected(self):
        """Test: text in place of number is rejected."""
        P = defaultParameters()
        P["llm"]["maxTokens"] = "many"
        with self.assertRaises(ValueError) as caught:
            validateParameters(P)
        self.assertEqual(str(caught.exception), "Parameter llm.maxTokens must be a number in tokens.")

    def test_unknown_option_is_rejected(self):
        """Test: unknown option is rejected."""
        P = defaultParameters()
        P["llm"]["provider"] = "other"
        with self.assertRaises(ValueError) as caught:
            validateParameters(P)
        self.assertEqual(str(caught.exception),
                         "Parameter llm.provider = other is not one of: anthropic, openai.")

    def test_unknown_and_missing_parameters_are_rejected(self):
        """Test: unknown and missing parameters are rejected."""
        P = defaultParameters()
        P["search"]["notInTable"] = 1
        with self.assertRaises(ValueError) as caught:
            validateParameters(P)
        self.assertEqual(str(caught.exception),
                         "Parameter search.notInTable is not in the parameter table.")
        P = defaultParameters()
        del P["llm"]["timeout"]
        with self.assertRaises(ValueError) as caught:
            validateParameters(P)
        self.assertEqual(str(caught.exception), "Parameter llm.timeout is missing.")

    def test_defaults_agree_with_the_shared_reference(self):
        # The MATLAB test compares its own dump with the same file.
        """Test: defaults agree with the shared reference."""
        reference = (PROJECT / "verification" / "parameter_defaults_reference.txt").read_text(encoding="utf-8")
        self.assertEqual(defaultsDump(defaultParameters()), reference)


if __name__ == "__main__":
    unittest.main()
