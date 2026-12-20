"""write_parameter_reference: write verification/parameter_defaults_reference.txt.

The file holds one line "path=value" per parameter, as Python reads the
shared table. The Python and MATLAB test suites both compare their own
defaults with it, so a difference between the two languages fails a test.
Run it again after any change of shared/parameters.csv.
"""
import sys
from pathlib import Path

# Find the project folder and make the package and the test helper importable.
PROJECT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(PROJECT / "Python" / "code"))
sys.path.insert(0, str(PROJECT / "Python" / "tests"))

from openalex_research_assistant import defaultParameters  # noqa: E402
from test_parameters import defaultsDump  # noqa: E402

# Write the dump of the defaults.
target = PROJECT / "verification" / "parameter_defaults_reference.txt"
target.write_text(defaultsDump(defaultParameters()), encoding="utf-8")
print("Wrote", target.relative_to(PROJECT))
