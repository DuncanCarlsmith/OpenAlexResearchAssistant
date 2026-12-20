#!/bin/bash
# run_chladni_search.sh: a new search on Chladni figures with every option written out.
#
# Purpose: Send the search of the Chladni example to OpenAlex again and have the
#     model screen the records, extract the content of the abstracts and write
#     the summary. The settings are those of the example.
# Usage, from any folder, in a terminal of macOS or Linux:
#     bash "<project folder>/Python/examples/run_chladni_search.sh"
# Inputs: none. To change a setting, edit the value after its option below.
# Outputs: the files of the run in the folder output of the project folder,
#     with the date and time of the run in each name. The script run_search.py
#     prints the location of the HTML page and opens it in the web browser.
# Requirements: Python 3 under the command name python3. A key for the model in the
#     environment variable ANTHROPIC_API_KEY or in the key file
#     keys/ANTHROPIC_API_KEY.txt next to the project folder. The requests to
#     the model are charged to the account of that key.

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

# Make a live run with every setting written out. The first two values are the search text and the topic.
python3 "$PROJECT/Python/run_search.py" \
    "Chladni plate" \
    "how sand and powder form Chladni figures on vibrating plates" \
    --hint "plate material, plate size, frequency" \
    --provider anthropic \
    --model claude-haiku-5-5 \
    --min-score 3 \
    --max-results 100 \
    --snowball none \
    --output "$PROJECT/output"
