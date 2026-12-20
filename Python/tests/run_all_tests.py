"""run_all_tests: run every Python test and write the results to a file.

The results go to Python/tests/results/python_test_results.txt, with the
Python version, so that the run can be compared with the reference results in
the verification folder.
"""
import io
import platform
import sys
import unittest
from datetime import datetime
from pathlib import Path

# Find the tests folder from the location of this file.
TESTS = Path(__file__).resolve().parent
sys.path.insert(0, str(TESTS))

# Collect every test file of the folder and run the tests into a text buffer.
print("Step 1 of 2. Run the tests.")
suite = unittest.defaultTestLoader.discover(str(TESTS), pattern="test_*.py")
buffer = io.StringIO()
result = unittest.TextTestRunner(stream=buffer, verbosity=2).run(suite)

# Write the versions, the counts and the test log to the results file.
print("Step 2 of 2. Write the results file.")
lines = ["OpenAlexResearchAssistant Python test results",
         "Date: " + datetime.now().astimezone().strftime("%Y-%m-%d %H:%M %Z"),
         "Python: " + platform.python_version(),
         "Tests run: %d" % result.testsRun,
         "Failures: %d" % len(result.failures),
         "Errors: %d" % len(result.errors),
         "", buffer.getvalue()]
target = TESTS / "results" / "python_test_results.txt"
target.parent.mkdir(exist_ok=True)
target.write_text("\n".join(lines), encoding="utf-8")
print("Tests run: %d, failures: %d, errors: %d" % (result.testsRun, len(result.failures), len(result.errors)))
sys.exit(0 if result.wasSuccessful() else 1)
