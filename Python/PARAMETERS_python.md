# OpenAlexResearchAssistant parameters, Python

Written by Python/tools/check_code.py from shared/parameters.csv and from the code. A change belongs in shared/parameters.csv.

| path | default | unit | rule | class | Try this | read by | description |
|---|---|---|---|---|---|---|---|
| package.version | 0.3.0 |  | any | numerical setting | no | _manifest, _runSynthesize, openAlexReport | Version of the package written into every output file. |
| search.baseUrl | https://api.openalex.org |  | any | data value | no | _get | Root address of the OpenAlex API. |
| search.maxResults | 100 | records | range 1 10000 | model parameter | yes | openAlexSearch, readArguments | Largest number of records retrieved by one search. |
| search.maxResultsLimit | 10000 | records | range 1 10000 | data value | no | _fetchWorks, openAlexSearch | Largest number of records that OpenAlex returns by page number. |
| search.mode | keyword |  | options keyword semantic both | model parameter | yes | openAlexSearch | Kind of search: keyword, semantic (by meaning), or both merged. |
| search.fields | title_abstract_keywords |  | options title_abstract_keywords title_abstract title all | model parameter | yes | openAlexSearch | Fields matched by a keyword search. The value all includes the full text. |
| search.semanticMaxResults | 50 | records | range 1 50 | data value | no | openAlexSearch | Largest number of records that a semantic search returns. |
| search.semanticPause | 1.1 | s | range 0 60 | numerical setting | no | openAlexSearch | Pause before a semantic search request. |
| search.perPage | 100 | records | range 1 100 | numerical setting | no | openAlexSearch | Number of records requested in one page. |
| search.pagePause | 0.15 | s | range 0 10 | numerical setting | no | _fetchWorks | Pause between two page requests. |
| search.timeout | 60 | s | range 1 600 | numerical setting | no | _get | Longest wait for one OpenAlex reply. |
| search.retryCount | 4 | attempts | range 1 10 | numerical setting | no | _get | Number of attempts for one OpenAlex request. |
| search.retryBase | 2 | s | range 1 60 | numerical setting | no | _get | Base of the waiting time before attempt k, which is the base raised to the power k. |
| search.authorCandidates | 5 | records | range 1 25 | numerical setting | no | _resolveAuthor | Number of author matches requested when an author name is resolved. |
| search.fromYear |  | year | range 1000 2100 | model parameter | yes | openAlexSearch | First publication year kept, or empty for no lower limit. |
| search.toYear |  | year | range 1000 2100 | model parameter | yes | openAlexSearch | Last publication year kept, or empty for no upper limit. |
| search.minCitations | 0 | citations | range 0 1000000 | model parameter | yes | openAlexSearch | Records with this citation count or fewer are left out when the value is above zero. |
| search.retryStatus | 429 502 503 504 | HTTP status | list 400 599 | data value | no | _get | HTTP status values after which an OpenAlex request is repeated. |
| search.successStatus | 200 | HTTP status | range 200 299 | data value | no | _get, _resolveAuthor | HTTP status value of a successful request. |
| search.badRequestStatus | 400 | HTTP status | range 400 499 | data value | no | _fetchWorks, _get | HTTP status value after which the request is repeated without the select list. |
| search.refusedStatus | 401 403 | HTTP status | list 400 499 | data value | no | _get | HTTP status values of a request refused for lack of a valid key. |
| search.errorChars | 300 | characters | range 50 5000 | figure setting | no | _fetchWorks, _get | Longest part of an OpenAlex error message that is printed. |
| snowball.topReferences | 25 | records | range 1 200 | model parameter | no | _snowballRefs | Number of most-shared references added by reference snowballing. |
| snowball.seeds | 5 | records | range 1 50 | model parameter | no | _snowballCites | Number of most-cited records whose citing works are fetched. |
| snowball.perSeed | 20 | records | range 1 200 | model parameter | no | _snowballCites | Number of citing works fetched for each seed record. |
| snowball.idsPerRequest | 50 | records | range 1 100 | numerical setting | no | _snowballRefs | Number of work IDs in one filter of a snowball request. |
| screen.batchSize | 8 | records | range 1 50 | numerical setting | no | _runScreen | Number of records sent to the model in one screening request. |
| screen.abstractChars | 1500 | characters | range 100 20000 | numerical setting | no | _runScreen | Longest abstract text sent for screening. |
| screen.reasonWords | 25 | words | range 5 200 | numerical setting | no | _runScreen | Longest reason requested from the model for a screening score. |
| screen.scoreMin | 0 | score | range 0 5 | model parameter | no | _runScreen | Lowest relevance score. |
| screen.scoreMax | 5 | score | range 0 5 | model parameter | no | _runScreen | Highest relevance score. |
| extract.abstractChars | 3000 | characters | range 100 20000 | numerical setting | no | _runExtract | Longest abstract text sent for extraction. |
| extract.minScore | 3 | score | range 0 5 | model parameter | yes | _runExtract | Lowest screening score of a record sent for extraction. |
| synthesize.maxPapers | 40 | records | range 1 500 | model parameter | yes | _runSynthesize | Largest number of records sent to the model for a synthesis. |
| synthesize.abstractChars | 3000 | characters | range 100 20000 | numerical setting | no | _runSynthesize | Longest abstract text sent for a synthesis. |
| synthesize.minScore | 3 | score | range 0 5 | model parameter | yes | _runSynthesize | Lowest screening score of a record used in a synthesis. |
| synthesize.authorsShown | 3 | names | range 1 20 | figure setting | no | _runSynthesize | Number of author names sent to the model for each record. |
| synthesize.maxTokens | 8000 | tokens | range 256 64000 | numerical setting | no | openAlexAnalyze | Largest number of tokens in the reply of the synthesis. |
| llm.provider | anthropic |  | options anthropic openai | model parameter | no | openAlexAnalyze | Provider of the model API. |
| llm.anthropicBaseUrl | https://api.anthropic.com |  | any | data value | no | openAlexAnalyze | Root address of the Anthropic API. |
| llm.anthropicVersion | 2023-06-01 |  | any | data value | no | _complete | Value of the anthropic-version request header. |
| llm.openaiBaseUrl | https://api.openai.com/v1 |  | any | data value | no | openAlexAnalyze | Root address of an OpenAI-compatible API. |
| llm.maxTokens | 3000 | tokens | range 100 100000 | numerical setting | no | openAlexAnalyze | Largest number of tokens in one model reply. |
| llm.timeout | 120 | s | range 1 3600 | numerical setting | no | _complete | Longest wait for one model reply. |
| llm.retryCount | 4 | attempts | range 1 10 | numerical setting | no | _complete | Number of attempts for one model request. |
| llm.retryBase | 2 | s | range 1 60 | numerical setting | no | _complete | Base of the waiting time before attempt k, which is the base raised to the power k. |
| llm.retryStatus | 429 500 502 503 529 | HTTP status | list 400 599 | data value | no | _complete | HTTP status values after which a model request is repeated. |
| llm.successStatus | 200 | HTTP status | range 200 299 | data value | no | _complete | HTTP status value of a successful request. |
| llm.errorChars | 300 | characters | range 50 5000 | figure setting | no | _complete | Longest part of a server error message that is printed. |
| reference.maxAuthors | 6 | names | range 1 50 | figure setting | no | formatReference | Number of authors printed in a reference before et al. is used. |
| report.headingLevels | 6 | levels | range 1 6 | numerical setting | no | _markdownToHtml | Deepest heading level of Markdown and HTML. |
| report.tabWidth | 4 | characters | range 1 8 | numerical setting | no | _markdownToHtml | Number of spaces that replace a tab at the start of a line. |
| llm.model |  |  | any | model parameter | no | openAlexAnalyze | Name of the model, as the provider writes it. Empty to take the name from the Model option or from the environment variable OPENALEX_RESEARCH_ASSISTANT_MODEL. |
| analyze.minTopicCharacters | 3 | characters | range 1 50 | numerical setting | no | openAlexAnalyze | Smallest number of letters and digits in the topic of a screening or a synthesis. |
| cache.folderName | .openalex_research_assistant_cache |  | any | numerical setting | no | openAlexAnalyze | Name of the folder beside the input file in which model replies are kept for reuse. |
| export.csvBom | 239 187 191 | byte | list 0 255 | data value | no | exportRecords | Bytes written at the start of the CSV file so that spreadsheet programs read it as UTF-8. |
| checks.maxUncommentedLines | 3 | lines | range 1 20 | numerical setting | no | none yet | Largest run of code lines without a comment that the standards check accepts. |
| figure.left | 60 | pixels | range 0 4000 | figure setting | no | none yet | Distance of a figure from the left edge of the screen. |
| figure.bottom | 60 | pixels | range 0 4000 | figure setting | no | none yet | Distance of a figure from the lower edge of the screen. |
| figure.width | 640 | pixels | range 200 4000 | figure setting | no | none yet | Width of a figure of the Live Script. |
| figure.height | 420 | pixels | range 200 4000 | figure setting | no | none yet | Height of a figure of the Live Script. |
| figure.fontSize | 10 | points | range 6 24 | figure setting | no | none yet | Font size of the axes and the text of a figure. |
| figure.fontName | Helvetica |  | any | figure setting | no | none yet | Font of the axes and the text of a figure. |
| figure.yearBin | 25 | years | range 1 100 | figure setting | no | none yet | Width of one bar in the figure of publication years. |
| figure.pictureWidth | 900 | pixels | range 300 3000 | figure setting | no | none yet | Width of the figure with the picture of a summary page. |
| table.rows | 10 | rows | range 1 100 | figure setting | no | none yet | Largest number of rows in a table of records or quantities of the Live Script. |
| table.textChars | 40 | characters | range 10 200 | figure setting | no | none yet | Largest number of characters of a title or a value in a table of the Live Script. |
