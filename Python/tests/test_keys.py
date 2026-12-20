"""test_keys: tests of openAlexKeyStatus, the report of the available API keys.

Kind: verification. The tests set and remove an environment variable with a
name that no service uses, so no key of the user is read or changed. The
MATLAB file tests/testKeys.m has the same tests.
"""
import os
import sys
import unittest
from pathlib import Path

PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))

import json  # noqa: E402

from openalex_research_assistant import findKey, openAlexKeyStatus, openAlexModels  # noqa: E402

NAME = "OPENALEX_RESEARCH_ASSISTANT_TEST_KEY"


class Keys(unittest.TestCase):
    """Tests of the report of the available API keys."""
    def test_a_key_in_the_environment_is_found_and_is_not_returned(self):
        """Test: a key in the environment is found and is not returned."""
        secret = "test-value-not-a-key"
        os.environ[NAME] = secret
        try:
            status = openAlexKeyStatus([NAME])[0]
        finally:
            del os.environ[NAME]
        self.assertTrue(status["found"])
        self.assertEqual(status["source"], "environment variable")
        self.assertEqual(sorted(status), ["found", "name", "source"])
        self.assertNotIn(secret, status["name"] + status["source"])

    def test_an_absent_key_is_reported_as_not_found(self):
        """Test: an absent key is reported as not found."""
        os.environ.pop(NAME + "_ABSENT", None)
        status = openAlexKeyStatus([NAME + "_ABSENT"])[0]
        self.assertFalse(status["found"])
        self.assertEqual(status["source"], "not found")

    def test_the_default_names_are_the_three_of_the_package(self):
        """Test: the default names are the three of the package."""
        status = openAlexKeyStatus()
        self.assertEqual([row["name"] for row in status], ["OPENALEX_API_KEY", "ANTHROPIC_API_KEY", "OPENAI_API_KEY"])
        self.assertTrue(all(row["source"] in ("environment variable", "key file", "not found") for row in status))

    def test_a_name_and_curly_quotes_around_a_key_are_removed(self):
        """Test: a name and curly quotes around a key are removed."""
        for stored in ("test-value_1", '"test-value_1"', "anthropic_key=\u201ctest-value_1\u201d",
                       "export NAME = 'test-value_1'  "):
            os.environ[NAME] = stored
            try:
                self.assertEqual(findKey(NAME), "test-value_1")
            finally:
                del os.environ[NAME]

    def test_a_key_with_a_wrong_character_is_refused_and_not_shown(self):
        """Test: a key with a wrong character is refused and not shown."""
        os.environ[NAME] = "test\u201cvalue secret"
        try:
            with self.assertRaises(ValueError) as caught:
                findKey(NAME)
            status = openAlexKeyStatus([NAME])[0]
        finally:
            del os.environ[NAME]
        self.assertNotIn("secret", str(caught.exception))
        self.assertIn("position 5", str(caught.exception))
        self.assertFalse(status["found"])
        self.assertEqual(status["source"], "environment variable, not usable")

    def test_the_model_list_has_the_model_of_the_example(self):
        """Test: the model list has the model of the example."""
        models = openAlexModels()
        self.assertTrue(all(sorted(row) == ["model", "note", "provider"] for row in models))
        self.assertTrue(all(row["provider"] in ("anthropic", "openai") and row["model"] for row in models))
        settings = json.loads((PROJECT / "examples" / "chladni" / "settings.json").read_text(encoding="utf-8"))
        self.assertIn((settings["provider"], settings["model"]), [(row["provider"], row["model"]) for row in models])

    def test_the_example_settings_agree_with_the_example_files(self):
        """Test: the example settings agree with the example files."""
        settings = json.loads((PROJECT / "examples" / "chladni" / "settings.json").read_text(encoding="utf-8"))
        manifest = json.loads((PROJECT / "examples" / "chladni" / "chladni.manifest.json").read_text(encoding="utf-8"))
        self.assertEqual(settings["searchText"], manifest["search"]["query"])
        self.assertEqual(settings["topic"], manifest["search"]["semantic_query"])
        overview = (PROJECT / "examples" / "chladni" / "chladni.screen.extract.synthesize.md").read_text(encoding="utf-8")
        self.assertIn("> Model: %s %s" % (settings["provider"], settings["model"]), overview)
        self.assertIn("> Topic: " + settings["topic"], overview)


if __name__ == "__main__":
    unittest.main()
