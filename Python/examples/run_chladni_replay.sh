#!/bin/bash
# run_chladni_replay.sh: replay the Chladni example from its saved model replies.
#
# Purpose: Show the whole run of the package without a key and without a request.
#     The records and the replies of the model are read from the folder
#     examples/chladni.
# Usage, from any folder, in a terminal of macOS or Linux:
#     bash "<project folder>/Python/examples/run_chladni_replay.sh"
# Inputs: none. To change a setting, edit the value after its option below.
# Outputs: the files of the run in the folder output of the project folder,
#     with the date and time of the run in each name. The script run_search.py
#     prints the location of the HTML page and opens it in the web browser.
# Requirements: Python 3 under the command name python3. No key is needed.

# Stop with a message where the command python3 is not available.
if ! command -v python3 > /dev/null 2>&1; then
    echo "Python 3 was not found under the command name python3. Install Python 3 and run this script again."
    exit 1
fi

# Find the project folder from the location of this file, so that the current folder does not matter.
HERE="$(cd "$(dirname "$0")" && pwd)"
PROJECT="$(cd "$HERE/../.." && pwd)"

# Show the Python version in use.
python3 --version

# Replay the example. Without a search text and a topic, the script run_search.py reads the saved search and the saved replies.
python3 "$PROJECT/Python/run_search.py" --output "$PROJECT/output"
