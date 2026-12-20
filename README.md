# OpenAlexResearchAssistant

OpenAlexResearchAssistant is a MATLAB and Python package for a search of the OpenAlex index of scholarly works, the export of the references, and a digest of the records by an AI model of the user's choice. The package is not affiliated with OpenAlex.

The package holds two parallel packages, one in MATLAB and one in Python, with functions of the same names, inputs, and outputs. The functions of both read the files of the folder shared. The product of a run is a summary of the search results as an HTML page and as a Markdown file. In the summary, each citation is a link to a reference, and each reference has a link to the work.

The file index.html is a display page of the package for a web browser. The folder FexSubmission has the image, the keywords, and the introduction for the MATLAB File Exchange page of the package.

## Folders and files

- MATLAB/code/openAlexSearch.m and the Python function openAlexSearch. A search of OpenAlex by text, author name or ORCID, with year, citation and type filters, paging, and citation snowballing. The records are returned with the statistics of the set and a description of the search. With an export name, six files are written (JSONL, BibTeX, RIS, CSV, a reference list, and a manifest).
- MATLAB/code/openAlexAnalyze.m and the Python function openAlexAnalyze. Three tasks for an AI model of the user's choice. In the task screen, the model scores each record from 0 to 5 for relevance to a topic. In the task extract, the model returns the content of each abstract, and each quoted quantity is checked against the abstract. In the task synthesize, the model writes an overview with citations, and the reference list is built from the records.
- MATLAB/code/openAlexReport.m and the Python function openAlexReport. The conversion of a Markdown file, such as a synthesis, to an HTML page. In the page, each citation is a link to its entry in the reference list, and each entry is a link to the work at its DOI address or at OpenAlex. The page is written by the package alone, without a model and without another program.
- MATLAB/code/private and the Python modules records, metrics, export, and keys. The helper functions for the record fields, the statistics, the export files, and the API keys.
- MATLAB/code and Python/code/openalex_research_assistant/parameters.py. The functions defaultParameters, validateParameters, and parameterTable for the parameter table.
- shared/parameters.csv. The table of every number and setting of the package, with unit, rule, class, source, and description. The MATLAB and Python functions read this file.
- shared/models.csv. A list of model names, with one line per model that has the provider, the name, and a note. A user adds a line with a text editor when a provider changes its models. The list is read with the function openAlexModels. The functions of the package accept any model name and do not test a name against the list.
- shared/prompts. The four prompts sent to the model, as text files that a user can read and change.
- shared/record_fields.csv and shared/model_guidance.txt. The record fields with their descriptions, and the guidance lines written into each manifest.
- shared/test_fixtures. Canned replies of OpenAlex and of a model, used by the tests of both languages. No request is sent during a test.
- shared/report_style.css. The style of the HTML page, which a user can change.
- MATLAB/tests and Python/tests. 60 tests in MATLAB and 62 in Python. The 2 further Python tests are of the script run_search.py. 3 are live tests of the OpenAlex service, which are skipped without a network connection, 1 is a replay of the example from its saved model replies, and 5 are tests of the report of the available keys, of the list of model names, and of the settings of the example, and a runner that writes a results file.
- Python/tools. The code checks (check_code.py) and the four scripts that write the reference files.
- MATLAB/OpenAlexResearchAssistant.m. The Live Script, in the plain-text format of MATLAB R2025a and later. With its default settings, the Live Script is a replay of the Chladni example and needs no network connection and no API key.
- examples/chladni. The files of one live run on Chladni figures, made on 19 December 2026: 142 records, their screening and extraction, the overview as Markdown and HTML, and the 110 model replies in the folder model_replies. The file settings.json has the search text, the topic, the hint, the provider, the model, and the lowest score of that run. The script makeChladniExample.m of the folder makes the files again with live requests.
- docs/summary_page_example.png. A picture of three parts of a summary page, made on 20 December 2026 from a search on the asteroids found by the Rubin Observatory. The Live Script shows it as its Figure 1.
- verification. The reference files with which the tests of both languages are compared, and the saved test results of each stage.
- index.html and the folder site. A display page of the package for a web browser or for GitHub Pages, with short pages on the steps of a run, the keys, and the tests, and with the summary page of the Chladni example. No file is loaded from another site.
- FexSubmission. The files for the MATLAB File Exchange page of the package. They are the image OpenAlexResearchAssistant.jpg, the keywords in keywords.txt, and the introduction with links in FexSubmissionIntroduction.md.

## Functions

The lists below have every function of the package with one line on what it does, taken from the first line of its header. The header of each function has its inputs, outputs, options, and tests. In MATLAB, the command help with a function name prints the header.

Functions that a user calls, with the same names in MATLAB (folder MATLAB/code) and in Python (package openalex_research_assistant):

- openAlexSearch. Search OpenAlex and return a set of records.
- openAlexAnalyze. Digest a set of records with an AI model.
- openAlexReport. Write a Markdown file as an HTML page.
- openAlexKeyStatus. Report which API keys are available, without the keys.
- openAlexModels. Return the list of model names kept in shared/models.csv.
- defaultParameters. Return the default value of every parameter.
- validateParameters. Check every parameter against its rule.
- parameterTable. Return the rows of the shared parameter table.

Helper functions of MATLAB, one per file in the folder MATLAB/code/private:

- computeMetrics. Return the statistics of a set of records.
- exportRecords. Write the six export files of a set of records.
- findKey. Return an API key from the environment or from the keys folder.
- formatReference. Return one line of a reference list for a record.
- pageRange. Return the page range of a record.
- parseParameterValue. Convert the text of a default into a value.
- readParameterRows. Read shared/parameters.csv as a struct array of text fields.
- readSharedCsv. Read one CSV file of the shared folder as a struct array.
- recordsFromPage. Turn the text of one OpenAlex page into records.
- sha256Hex. Return the SHA-256 digest of a text in hexadecimal.
- sharedFolder. Return the location of the folder shared by MATLAB and Python.
- splitName. Split a display name into family name and given names.
- utcStamp. Return the current UTC time as yyyy-mm-ddTHH:MM:SSZ.
- writeTextFile. Write a text to a file in UTF-8.

Functions of Python, by module of the folder Python/code/openalex_research_assistant. A name that starts with an underscore is a helper function of its module.

- analyze.py, `_defaultTransport`. Post one request to a model API.
- analyze.py, `_prompt`. Read a prompt file and fill in its placeholders.
- analyze.py, `_complete`. Send one prompt to the model and return its reply.
- analyze.py, `_parseJson`. Return the first JSON array or object in a model reply.
- analyze.py, `_hasAbstract`. Return true where a record has a usable abstract.
- analyze.py, `_abstractFor`. Return the abstract text that is sent to the model.
- analyze.py, `_yearText`. Return the year of a record as text.
- analyze.py, `_score`. Return the screening score of a record, or zero.
- analyze.py, `_atOrAbove`. Keep the records at or above the score limit.
- analyze.py, `_normalize`. Return a text in lower case with single spaces.
- analyze.py, `_runScreen`. Score each record for relevance to a topic.
- analyze.py, `_runExtract`. Extract structured content from each abstract.
- analyze.py, `_surname`. Return the family name of the first author of a record.
- analyze.py, `_escape`. Put a backslash before the characters \ \` \* \_ \< \>.
- analyze.py, `_linkCitations`. Replace bracketed IDs by linked author-year citations.
- analyze.py, `_runSynthesize`. Write a cited overview of the records.
- analyze.py, `openAlexAnalyze`. Digest a set of records with an AI model.
- export.py, `_splitName`. Split a display name into family name and given names.
- export.py, `_pageRange`. Return the page range of a record.
- export.py, `_texEscape`. Put a backslash before the characters & % $ # \_.
- export.py, `_bibKeys`. Return one BibTeX key per record.
- export.py, `formatReference`. Return one line of a reference list for a record.
- export.py, `_writeText`. Write a text to a file in UTF-8 with line feeds.
- export.py, `_bibtex`. Return the BibTeX text of a set of records.
- export.py, `_ris`. Return the RIS text of a set of records.
- export.py, `_csvField`. Return one value as a CSV field.
- export.py, `_csv`. Return the CSV text of a set of records.
- export.py, `_manifest`. Return the manifest of an export as a dict.
- export.py, `exportRecords`. Write the six export files of a set of records.
- keys.py, `findKey`. Return an API key from the environment or from the keys folder.
- keys.py, `openAlexKeyStatus`. Report which API keys are available, without the keys.
- keys.py, `openAlexModels`. Return the list of model names kept in shared/models.csv.
- metrics.py, `computeMetrics`. Return the statistics of a set of records.
- parameters.py, `_sharedFolder`. Return the location of the shared folder.
- parameters.py, `_readSharedCsv`. Read one CSV file of the shared folder.
- parameters.py, `_parseValue`. Convert the text of a default into a value.
- parameters.py, `parameterTable`. Return the rows of the shared parameter table.
- parameters.py, `defaultParameters`. Return the default value of every parameter.
- parameters.py, `validateParameters`. Check every parameter against its rule.
- records.py, `_text`. Return a value if it is text, and an empty text otherwise.
- records.py, `_number`. Return a value if it is a whole number, and zero otherwise.
- records.py, `_path`. Follow a chain of keys through nested dicts.
- records.py, `_shortId`. Return the part of an OpenAlex address after the last slash.
- records.py, `_rebuildAbstract`. Rebuild an abstract from the inverted index of OpenAlex.
- records.py, `_parseWork`. Flatten one OpenAlex work into a record.
- records.py, `recordsFromPage`. Turn the text of one OpenAlex page into records.
- report.py, `_escapeHtml`. Replace the characters that have a meaning in HTML.
- report.py, `_emphasis`. Convert Markdown bold and italic marks in escaped text.
- report.py, `_inline`. Convert the Markdown of one run of text to HTML.
- report.py, `_cells`. Split one line of a Markdown table into its cells.
- report.py, `_closeItem`. Write the text of the open list item.
- report.py, `_endItem`. Close the last written list item.
- report.py, `_closeLists`. Close the lists that are deeper than a depth.
- report.py, `_flushBlocks`. Write the open paragraph, block quote and lists.
- report.py, `_markdownToHtml`. Convert Markdown text to the lines of an HTML body.
- report.py, `_titleOf`. Return the text of the first top-level heading.
- report.py, `openAlexReport`. Write a Markdown file as an HTML page.
- search.py, `_defaultTransport`. Request one address and return the status and the text.
- search.py, `_buildAddress`. Build a request address from its parts.
- search.py, `_get`. Request one OpenAlex address, with repeats, and return the text.
- search.py, `_fetchWorks`. Page through the works endpoint and return records.
- search.py, `_resolveAuthor`. Return the OpenAlex ID of the best match of a name.
- search.py, `_snowballRefs`. Fetch the works cited most often by the records.
- search.py, `_snowballCites`. Fetch works that cite the most-cited records.
- search.py, `openAlexSearch`. Search OpenAlex and return a set of records.

Scripts:

- Python/run\_search.py. One whole run of the package from a terminal.
- Python/examples. Four shell scripts that start run\_search.py with every option written out.
- Python/tools/check\_code.py. The standards, parameter, and path checks for both languages.
- Python/tools, four scripts with names that start with write. The scripts write the reference files of the tests.
- MATLAB/tests/runAllTests.m and Python/tests/run\_all\_tests.py. The scripts run every test and write a results file.
- examples/chladni/makeChladniExample.m. The script that made the Chladni example with live requests.

## API keys and the model name

A key is read from an environment variable, OPENALEX_API_KEY for the search and ANTHROPIC_API_KEY or OPENAI_API_KEY for the analysis. Where the variable is not set, the first line of the file with the name of the variable and the ending .txt is read from a folder named keys beside the project folder. A key file is therefore outside the package and cannot enter a zip file or a repository.

The function openAlexKeyStatus returns, for each of the three names, whether a key was found and in which of the two places. The function does not return or print a key, and it sends no request, so a wrong or expired key is reported as found. A search is accepted by OpenAlex without a key, with lower limits. The steps to obtain the keys are in the Background of the Live Script.

The name of the model is given with the option Model, in the row llm.model of the parameter table, or in the environment variable OPENALEX_RESEARCH_ASSISTANT_MODEL. The package has no default model, because model names change.

## The Live Script

Open MATLAB/OpenAlexResearchAssistant.m in MATLAB and run it. The functions of the package read the records of the example, obtain the scores, the extracted contents, and the overview from the saved model replies, and write the report to the folder output of the project folder. No request is sent and no search is performed. With the 'Try this' item runLive set to true, the functions send a new search to OpenAlex and new requests to the model. For a search on another subject, the items searchText and topic are changed together. The Live Script warns if a live run has only one of them changed, and continues. The provider and the name of the model are two further items. The user is responsible for a model name that is spelled as in the list of the provider and that is available to the key of the user. Before a live run, the Live Script warns where a key is missing.

The Live Script writes its files into the folder output of the project folder, with the date and time of the run in each file name, so the files of earlier runs are kept. The file with the ending .html is the summary of the search results, with a link at each citation and at each reference. By default the Live Script opens that page in the web browser of the system at the end of the run, and it prints the location of the page and a line that opens the page when clicked. The Background of the Live Script has a part on a search of one's own, with the items to set.

## Kinds of search

A keyword search matches every word of the query. By default the words are matched in the title, the abstract, and the keywords of a work, and the most cited works come first. The option Fields changes the matched fields to title_abstract, to title, or to all. The value all includes the full text, where a common word pair matches many unrelated works. The uppercase words AND, OR, and NOT and phrases in double quotes are passed to OpenAlex unchanged.

For a semantic search (the option Mode with the value semantic), the query is a sentence or a paragraph, and the works closest in meaning are returned, at most 50. With the value both, the records of the keyword search and of the semantic search are merged into one set without duplicates. The option SemanticQuery has the sentence of the semantic part. For a query that is a list of texts, one keyword search is made per text, and the records are merged in the same way. The field origin of each record has the search that found it.

```
out = openAlexSearch('Chladni plate', 'Mode', 'both', 'SemanticQuery', 'how sand and powder form Chladni figures on vibrating plates');
```

## A first search and analysis

In MATLAB, after addpath of the folder MATLAB/code:

```
out = openAlexSearch('Chladni plate', 'MaxResults', 20, 'Export', 'chladni');
s = openAlexAnalyze('chladni.jsonl', 'Task', 'screen', 'Topic', 'how sand collects at nodal lines');
e = openAlexAnalyze(s.file, 'Task', 'extract', 'Hint', 'plate size, frequency');
d = openAlexAnalyze(e.file, 'Task', 'synthesize', 'Topic', 'how sand collects at nodal lines');
```

In Python, with Python/code on the module path:

```
from openalex_research_assistant import openAlexSearch, openAlexAnalyze
out = openAlexSearch("Chladni plate", maxResults=20, export="chladni")
s = openAlexAnalyze("chladni.jsonl", task="screen", topic="how sand collects at nodal lines")
```

Where records have screening scores, extraction and synthesis use the records with a score of at least 3. The option MinScore changes the limit. An abstract longer than the limit of the task is cut at a word, and the cut is marked in the text sent to the model.

The bibliographic data of each record (authors, year, venue, volume, issue, pages) are those of OpenAlex, unchanged. OpenAlex data can be wrong. For example, the OpenAlex record of Faraday's paper of 1831 in the Philosophical Transactions has the volume 52 and the issue 121, and the volume of the journal is 121.

The replies of the model are kept in a cache folder beside the input file. In a second run of the same request, nothing is sent to the model, and no API key is needed.

## A report in HTML

In the task synthesize, the overview is written as a Markdown file and, beside it, as an HTML page. In MATLAB, with the output d of the synthesis above:

```
web(d.html, '-browser')
```

The function openAlexReport converts any other Markdown file of the same kind:

```
r = openAlexReport(d.file);
```

In Python:

```
from openalex_research_assistant import openAlexReport
r = openAlexReport("chladni.screen.extract.synthesize.md")
```

The HTML file is written beside the Markdown file. With the links of the page, a reader can go from a statement to its reference and from the reference to the paper. No PDF file is written. A browser prints the page to PDF with its print command.

## A whole run in Python

The script Python/run_search.py makes in Python the run that the Live Script makes in MATLAB. It is started in a terminal, with the project folder as the current folder. The lines of a Python program are not typed at the prompt of the terminal.

Without arguments, the script is a replay of the Chladni example from its saved model replies. No key is needed and no request is sent:

```
python3 Python/run_search.py
```

With a search text and a topic, the script sends a new search to OpenAlex and new requests to the model. A key for the model must be available, as described under API keys and the model name:

```
python3 Python/run_search.py "Rubin asteroids" "Properties of new asteroids found to date by Rubin Observatory" --hint "size, orbital period, composition"
```

The folder Python/examples has four shell scripts for a terminal of macOS or Linux, each with every setting written out. Each script stops with a message if the command python3 is not available, and finds the project folder from its own location, so the current folder does not matter:

```
bash Python/examples/run_chladni_replay.sh
bash Python/examples/run_chladni_search.sh
bash Python/examples/run_rubin_search.sh
bash Python/examples/run_rubin_rotation_search.sh
```

The first is the replay of the Chladni example, without a key. With the second script the Chladni search is sent again, and the third script is a search on the asteroids found by the Rubin Observatory. The fourth script is a narrower and deeper search on the same asteroids, on their rotation, with 200 records of the keyword search, the option --snowball refs, and a lowest score of 4. With the second, the third, and the fourth script, requests are sent to the model, and its key is needed. A request whose reply is already in the folder output/model_replies is not sent again, so a repeated run has fewer requests. To change a setting, a user edits the value after its option in the script. The scripts were not written for Windows.

The other settings are options, shown with python3 Python/run_search.py --help. They are --provider (anthropic or openai), --model, --min-score, --max-results, --snowball (none, refs, cites, both), --output, and --no-browser. The script prints the model, which keys were found (never a key), the number of requests, and the location of the HTML page, and it opens the page in the web browser of the system. The files are written to the folder output of the project folder, with the date and time of the run in each name.

The model scores every record against the topic, so the search text and the topic are given for one subject. The model name is spelled as in the list of models of the provider. The user is responsible for a name that is available to the key of the user. The requests for the provider openai have been tested with saved replies and not with a live request. A key file in the folder keys is found by Python and by MATLAB. The key is best stored alone on one line. Quotes around it, straight or curly, and a leading name with an equals sign are removed. A key with any other wrong character is refused with a message that names the position and does not show the key. A key set with setenv inside MATLAB is not available in a terminal.

## Running the tests

In MATLAB, run the file MATLAB/tests/runAllTests.m with the run command and its full path. The results are written to MATLAB/tests/results/matlab_test_results.txt.

In a terminal, in the project folder:

```
python Python/tests/run_all_tests.py
python Python/tools/check_code.py
```

## License

BSD 3-Clause. The text is in the file LICENSE.
