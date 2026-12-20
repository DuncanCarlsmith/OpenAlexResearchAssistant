function out = openAlexSearch(query, varargin)
%OPENALEXSEARCH  Search OpenAlex and return a set of records.
%
% Purpose: Query the works of the OpenAlex index by keywords, by meaning,
%     by author or by ORCID, flatten them into records, add related works by
%     citation snowballing, compute the statistics of the set and write the
%     export files. Defined in Sections 3 and 6 of the design proposal and
%     changed in Stage S4b. The Python function openAlexSearch has the same
%     steps, requests the same addresses in the same order, and has the same
%     error messages.
% Inputs: query (char, or a cell array of char for several keyword searches
%     whose records are merged), '' for a search by author alone.
%     Name-value options:
%     'MaxResults' (records, for each query), 'FromYear' and 'ToYear' (year)
%     and 'MinCitations' (citations), each replacing the value of the
%     parameter table when given; 'WorkType' (char), an OpenAlex work type,
%     default '' for every type; 'Author' (char), a display name, default
%     '' for none; 'Orcid' (char), default '' for none; 'Sort' (char), an
%     OpenAlex sort key of the keyword search, default
%     'cited_by_count:desc'; 'ApiKey' (char), by default the key found by
%     findKey under OPENALEX_API_KEY; 'Mode' (char), one of keyword,
%     semantic and both, by default search.mode; 'Fields' (char), the fields
%     matched by a keyword search, one of title_abstract_keywords,
%     title_abstract, title and all, by default search.fields;
%     'SemanticQuery' (char), the sentence or paragraph of the semantic
%     search, by default the first query; 'Snowball' (char), one of none,
%     refs, cites and both, default none; 'Export' (char), the base path
%     of the export files, default '' for none; 'Parameters', a parameter struct, by default
%     defaultParameters(); 'Transport', a function handle
%     [status, text] = f(address, timeout) used in tests; 'Sleep', a
%     function handle of a time in s, default @pause; 'Verbose' (logical),
%     default true; 'NowYear'
%     (double), by default the current year.
% Outputs: out, a struct with records (struct array, fields of
%     shared/record_fields.csv, or struct([]) for no result), metrics
%     (struct from computeMetrics) and search (struct with query, queries,
%     mode, fields, semantic_query, filter, sort, max_results, snowball,
%     author and total_matching). The field origin of a record is search
%     for a keyword search, semantic, 'search semantic' for a work found by
%     both, or snowball_refs or snowball_cites. In MATLAB, out.papers is the
%     same set as a table with one row per record.
% Equations: the statistics are equations (1) to (3) of computeMetrics.
%     total_matching is the sum, over the keyword queries, of the number of
%     matching works that OpenAlex reports.
% Simplifications: the author name is resolved to the first match of
%     OpenAlex. At most search.maxResultsLimit records can be paged. A
%     semantic search returns at most search.semanticMaxResults records in
%     the order of OpenAlex, without the sort key. OpenAlex has no citation
%     filter for a semantic search, so the records of a semantic search at
%     or below MinCitations are removed after the request.
% Random draw order: no random numbers are used.
% Input checks: error OpenAlexResearchAssistant:search with one of these
%     messages.
%     "Give a query, an author, or an ORCID."
%     "Snowball must be one of: none, refs, cites, both."
%     "Mode must be one of: keyword, semantic, both."
%     "Fields must be one of: title_abstract_keywords, title_abstract,
%     title, all."
%     "A semantic search needs a query."
%     "A semantic search cannot be limited by ORCID. Give the author name."
%     "No OpenAlex author matches "<name>"."
%     "OpenAlex refused the request (HTTP <status>). Set a free API key
%     from openalex.org in the environment variable OPENALEX_API_KEY."
%     "OpenAlex request failed (HTTP <status>): <text>"
%     "OpenAlex reply was not valid JSON."
%     The parameter messages of validateParameters also apply, and the
%     error OpenAlexResearchAssistant:key of findKey for a stored key that
%     is not usable. A request that gets no reply (no network, timeout)
%     ends with "OpenAlex request failed (HTTP 0): <text>".
% Covering tests: tests/testSearch.m.

    % Read the options.
    parser = inputParser;
    parser.FunctionName = 'openAlexSearch';
    names = {'MaxResults', 'FromYear', 'ToYear', 'MinCitations', 'Mode', 'Fields', 'Parameters', 'Transport', 'NowYear'};
    % Add the options whose default is empty.
    for k = 1:numel(names)
        parser.addParameter(names{k}, []);
    end
    % Give the text options and the logical options their defaults.
    textNames = {'WorkType', 'Author', 'Orcid', 'ApiKey', 'Export'};
    for k = 1:numel(textNames)
        parser.addParameter(textNames{k}, '');
    end
    % Give the sort key and the snowball mode their defaults.
    parser.addParameter('Sort', 'cited_by_count:desc');
    parser.addParameter('Snowball', 'none');
    parser.addParameter('SemanticQuery', '');
    % Wait with pause and print progress unless the caller chooses otherwise.
    parser.addParameter('Sleep', @pause);
    parser.addParameter('Verbose', true);
    parser.parse(varargin{:});
    % Take the parsed options.
    o = parser.Results;
    % Start from the parameter table and apply the options that were given.
    P = o.Parameters;
    if isempty(P)
        P = defaultParameters();
    end
    % Replace a table value by each option that was given.
    given = {'MaxResults', 'maxResults'; 'FromYear', 'fromYear'; 'ToYear', 'toYear'; 'MinCitations', 'minCitations'; ...
        'Mode', 'mode'; 'Fields', 'fields'};
    for k = 1:size(given, 1)
        if ~isempty(o.(given{k, 1}))
            % Store the option under the name of its table row.
            P.search.(given{k, 2}) = o.(given{k, 1});
        end
    end
    % Reject an unknown mode and unknown fields before the table check names them.
    fieldNames = {'title_abstract_keywords', 'title_abstract', 'title', 'all'};
    fieldParameters = {'search.title_abstract_keywords', 'search.title_and_abstract', 'search.title', 'search'};
    if ~any(strcmp(P.search.mode, {'keyword', 'semantic', 'both'}))
        % Stop with the list of the modes.
        fail('Mode must be one of: keyword, semantic, both.');
    end
    if ~any(strcmp(P.search.fields, fieldNames))
        fail('Fields must be one of: title_abstract_keywords, title_abstract, title, all.');
    end
    % Check every parameter against its rule.
    validateParameters(P);
    mode = P.search.mode;
    % List the queries that are not empty.
    queries = query;
    if ischar(queries)
        queries = {queries};
    end
    % Make a row of the queries without spaces around them.
    queries = strtrim(reshape(queries, 1, []));
    queries = queries(~cellfun(@isempty, queries));
    % Use the first query for the semantic search unless the caller gave its text.
    semanticText = strtrim(o.SemanticQuery);
    if isempty(semanticText) && ~isempty(queries)
        semanticText = queries{1};
    end
    % Reject an unknown snowball mode.
    if ~any(strcmp(o.Snowball, {'none', 'refs', 'cites', 'both'}))
        fail('Snowball must be one of: none, refs, cites, both.');
    end
    % Collect what every request needs.
    context = struct('P', P, 'sleep', o.Sleep, 'verbose', logical(o.Verbose), 'apiKey', o.ApiKey);
    if any(strcmp('ApiKey', parser.UsingDefaults))
        context.apiKey = findKey('OPENALEX_API_KEY');
    end
    % Use the transport of the caller, or webread by default.
    context.transport = o.Transport;
    if isempty(context.transport)
        success = P.search.successStatus;   % HTTP status
        % Pass the success status to the default transport.
        context.transport = @(address, timeout) defaultTransport(address, timeout, success);
    end
    % Reject a search without a subject.
    if isempty(queries) && isempty(o.Author) && isempty(o.Orcid)
        fail('Give a query, an author, or an ORCID.');
    end
    if ~strcmp(mode, 'keyword') && isempty(semanticText)
        % Stop where the semantic search has no text.
        fail('A semantic search needs a query.');
    end
    if ~strcmp(mode, 'keyword') && ~isempty(o.Orcid)
        fail('A semantic search cannot be limited by ORCID. Give the author name.');
    end
    % Build the filter of the keyword search and the filter of the semantic search.
    filters = cell(1, 0);
    semanticFilters = cell(1, 0);
    if ~isempty(P.search.fromYear)
        % Limit the keyword search by date and the semantic search by year.
        filters{end+1} = sprintf('from_publication_date:%d-01-01', P.search.fromYear);
        semanticFilters{end+1} = sprintf('publication_year:>%d', P.search.fromYear - 1);
    end
    % Add the upper year limit.
    if ~isempty(P.search.toYear)
        filters{end+1} = sprintf('to_publication_date:%d-12-31', P.search.toYear);
        semanticFilters{end+1} = sprintf('publication_year:<%d', P.search.toYear + 1);
    end
    % Keep the works cited more often than the limit.
    if P.search.minCitations > 0
        filters{end+1} = sprintf('cited_by_count:>%d', P.search.minCitations);
    end
    % Add the work type.
    if ~isempty(o.WorkType)
        filters{end+1} = ['type:' o.WorkType];
        semanticFilters{end+1} = ['type:' o.WorkType];
    end
    % Add the author to the filter, by ORCID or by the resolved name.
    authorInfo = [];
    if ~isempty(o.Orcid)
        filters{end+1} = ['authorships.author.orcid:https://orcid.org/' strrep(o.Orcid, 'https://orcid.org/', '')];
    % Use the author name where no ORCID was given.
    elseif ~isempty(o.Author)
        % Resolve an author name to an OpenAlex ID.
        [authorId, authorInfo] = resolveAuthor(context, o.Author);
        filters{end+1} = ['authorships.author.id:' authorId];
        semanticFilters{end+1} = ['authorships.author.id:' authorId];
    end
    % Join the filter parts with commas.
    filterText = strjoin(filters, ',');
    sortKey = o.Sort;
    limit = min(P.search.maxResults, P.search.maxResultsLimit);
    % Request no more works per page than are wanted.
    perPage = min(P.search.perPage, limit);
    records = struct([]);
    total = 0;
    % Run the keyword search in the modes keyword and both.
    if any(strcmp(mode, {'keyword', 'both'}))
        % Run one keyword search per query, or one search by author alone.
        searchName = fieldParameters{strcmp(P.search.fields, fieldNames)};
        texts = queries;
        if isempty(texts)
            % Search by author alone.
            texts = {''};
        end
        for q = 1:numel(texts)
            % Page through the works of the query.
            requestParameters = {searchName, texts{q}; 'filter', filterText; 'sort', sortKey};
            [fetched, count] = fetchWorks(context, requestParameters, limit, 'search', perPage);
            total = total + count;
            % Append the records that are not in the set yet.
            isNew = ~ismember(idsOf(fetched), idsOf(records));
            records = joinRecords(records, fetched(isNew));
            logLine(context, 'OpenAlexResearchAssistant: keyword search "%s": %d matching works, %d retrieved, %d new.', ...
                texts{q}, count, numel(fetched), sum(isNew));
        end
    end
    % Run the semantic search in the modes semantic and both.
    if any(strcmp(mode, {'semantic', 'both'}))
        % Run the semantic search with one request, after the pause that OpenAlex asks for.
        semanticLimit = min(limit, P.search.semanticMaxResults);
        context.sleep(P.search.semanticPause);   % s
        requestParameters = {'search.semantic', semanticText; 'filter', strjoin(semanticFilters, ',')};
        % Send the one request of the semantic search.
        fetched = fetchWorks(context, requestParameters, semanticLimit, 'semantic', semanticLimit);
        % Remove the works at or below the citation limit, which OpenAlex cannot filter here.
        if P.search.minCitations > 0 && ~isempty(fetched)
            fetched = fetched([fetched.citations] > P.search.minCitations);
        end
        % Mark each work that the keyword search found too.
        isNew = ~ismember(idsOf(fetched), idsOf(records));
        both = find(ismember(idsOf(records), idsOf(fetched)));
        for k = both
            % Record both origins.
            records(k).origin = 'search semantic';
        end
        % Append the works found by the semantic search alone.
        records = joinRecords(records, fetched(isNew));
        logLine(context, 'OpenAlexResearchAssistant: semantic search: %d retrieved, %d new.', numel(fetched), sum(isNew));
    end
    % Add the works cited most often by the records.
    added = struct([]);
    if any(strcmp(o.Snowball, {'refs', 'both'}))
        added = joinRecords(added, snowballRefs(context, records));
    end
    % Add the works that cite the most-cited records.
    if any(strcmp(o.Snowball, {'cites', 'both'}))
        added = joinRecords(added, snowballCites(context, records));
    end
    % Append each added record whose ID is new.
    have = idsOf(records);
    for k = 1:numel(added)
        if ~any(strcmp(added(k).id, have))
            % Append the record to the set.
            have{end+1} = added(k).id; %#ok<AGROW>
            records = joinRecords(records, added(k));
        end
    end
    logLine(context, 'OpenAlexResearchAssistant: %d records in the set.', numel(records));
    % Take the current year unless the caller gave one.
    nowYear = o.NowYear;
    if isempty(nowYear)
        today = clock();
        % Take the year from the clock of the computer.
        nowYear = today(1);
    end
    % Compute the statistics and describe the search.
    isAuthorSearch = ~isempty(o.Orcid) || ~isempty(o.Author);
    metrics = computeMetrics(records, isAuthorSearch, nowYear);
    semanticUsed = '';
    % Record the text of the semantic search where one was made.
    if ~strcmp(mode, 'keyword')
        semanticUsed = semanticText;
    end
    search = struct('query', strjoin(queries, ' | '), 'queries', {queries}, 'mode', mode, 'fields', P.search.fields, ...
        'semantic_query', semanticUsed, 'filter', filterText, 'sort', sortKey, 'max_results', limit, 'snowball', o.Snowball);
    % Add the description of the resolved author and the count of matching works.
    search.author = authorInfo;
    search.total_matching = total;
    % Write the export files where a base path was given.
    if ~isempty(o.Export)
        exportRecords(records, o.Export, search, metrics, P, context.verbose);
    end
    out = struct('metrics', metrics, 'search', search);
    % Return the records with the statistics and the search.
    out.records = records;
    % Add the records as a table, which MATLAB has and Octave lacks.
    if exist('OCTAVE_VERSION', 'builtin') == 0
        out.papers = table();
        if ~isempty(records)
            % Convert the struct array to a table with one row per record.
            out.papers = struct2table(records(:), 'AsArray', true);
        end
    end
end

function fail(varargin)
%FAIL  Stop with the error identifier of the search and a message.
%
% Inputs: a format and its arguments, as for sprintf.
% Outputs: none.
% Equations: none.

    error('OpenAlexResearchAssistant:search', '%s', sprintf(varargin{:}));
end

function logLine(context, varargin)
%LOGLINE  Print one progress line when the search is verbose.
%
% Inputs: context (struct) with the field verbose; a format and its
%     arguments, as for sprintf.
% Outputs: none.
% Equations: none.

    if context.verbose
        fprintf('%s\n', sprintf(varargin{:}));
    end
end

function ids = idsOf(records)
%IDSOF  Return the IDs of a set of records as a cell array.
%
% Inputs: records (struct array, possibly struct([])).
% Outputs: ids, a 1-by-N cell array of char.
% Equations: none.

    ids = cell(1, 0);
    if ~isempty(records)
        ids = {records.id};
    end
end

function joined = joinRecords(a, b)
%JOINRECORDS  Join two sets of records, either of which may be empty.
%
% Inputs: a and b (struct arrays, possibly struct([])).
% Outputs: joined (struct array).
% Equations: none.

    if isempty(a)
        joined = b;
    elseif isempty(b)
        % Return the first set where the second is empty.
        joined = a;
    else
        joined = [a(:)' b(:)'];
    end
end

function [status, text] = defaultTransport(address, timeout, success)
%DEFAULTTRANSPORT  Request one address with webread.
%
% Inputs: address (char); timeout (double), the longest wait in s; success
%     (double), the HTTP status reported for a reply without an error.
% Outputs: status (double), the HTTP status, or 0 where the error message
%     of webread has none; text (char), the body or the error message.
% Equations: none.

    options = weboptions('ContentType', 'text', 'Timeout', timeout, 'UserAgent', 'OpenAlexResearchAssistant');
    try
        % Read the reply of a successful request.
        text = webread(address, options);
        status = success;
    catch err
        % Read the HTTP status from the error message of webread.
        text = err.message;
        status = str2double(regexp(text, '(?<!\d)\d\d\d(?!\d)', 'match', 'once'));
        % Report the status 0 for a message without a status.
        if isnan(status)
            status = 0;
        end
    end
end

function address = buildAddress(base, path, parameters)
%BUILDADDRESS  Build a request address from its parts.
%
% Inputs: base (char), the root address; path (char), for example 'works';
%     parameters, an N-by-2 cell array of names and values in the order of
%     the address. A row with an empty value is left out.
% Outputs: address (char), base/path?name=value&..., with every value
%     percent-encoded except letters, digits and the characters - _ . ~.
% Equations: none.

    pairs = cell(1, 0);
    for k = 1:size(parameters, 1)
        % Write a number as text.
        value = parameters{k, 2};
        if isnumeric(value)
            value = sprintf('%d', value);
        end
        % Leave out a parameter without a value.
        if isempty(value)
            continue
        end
        % Encode each byte of the UTF-8 form that is not an unreserved character.
        bytes = unicode2native(value, 'UTF-8');
        encoded = arrayfun(@(b) sprintf('%%%02X', b), bytes, 'UniformOutput', false);
        keep = ~cellfun(@isempty, regexp(cellstr(char(bytes(:))), '^[A-Za-z0-9._~-]$', 'once'));
        % Keep the unreserved characters as they are.
        encoded(keep) = cellstr(char(bytes(keep)'));
        pairs{end+1} = [parameters{k, 1} '=' strjoin(encoded, '')]; %#ok<AGROW>
    end
    address = [regexprep(base, '/+$', '') '/' path '?' strjoin(pairs, '&')];
end

function [status, text] = getText(context, path, parameters)
%GETTEXT  Request one OpenAlex address, with repeats, and return the text.
%
% Inputs: context (struct) with P, apiKey, transport and sleep; path (char);
%     parameters, an N-by-2 cell array of names and values.
% Outputs: status (double), the success status, or the bad request status,
%     which the caller handles; text (char), the body.
% Equations: the wait before attempt k + 1 is retryBase^k s.

    P = context.P;
    address = buildAddress(P.search.baseUrl, path, [parameters; {'api_key', context.apiKey}]);
    budgetWords = {'Insufficient budget', 'daily_budget'};
    % Request the address up to search.retryCount times.
    for attempt = 1:P.search.retryCount
        % Request the address and return a successful or a bad-request reply.
        timeout = P.search.timeout;   % s
        [status, text] = context.transport(address, timeout);
        if status == P.search.successStatus || status == P.search.badRequestStatus
            return
        end
        % Stop repeating after the last attempt, a final status or an exhausted budget.
        noBudget = any(cellfun(@(w) ~isempty(strfind(text, w)), budgetWords)); %#ok<STREMP>
        final = ~any(status == P.search.retryStatus) || noBudget;
        if final || attempt == P.search.retryCount
            break
        end
        % Wait before the next attempt.
        wait = P.search.retryBase ^ attempt;   % s
        context.sleep(wait);
    end
    % Remove the key from the message before it is raised.
    if ~isempty(context.apiKey)
        text = strrep(text, context.apiKey, '[key removed]');
    end
    % Report a refused request with the advice to set a key.
    if any(status == P.search.refusedStatus) || noBudget
        fail(['OpenAlex refused the request (HTTP %d). Set a free API key from ' ...
            'openalex.org in the environment variable OPENALEX_API_KEY.'], status);
    end
    fail('OpenAlex request failed (HTTP %d): %s', status, text(1:min(end, P.search.errorChars)));
end

function [records, count] = fetchWorks(context, parameters, maxResults, origin, perPage)
%FETCHWORKS  Page through the works endpoint and return records.
%
% Inputs: context (struct); parameters, an N-by-2 cell array for the search,
%     the filter and the sort; maxResults (double), the largest number of
%     records; origin (char); perPage (double), records per page.
% Outputs: records (struct array, possibly struct([])); count (double), the
%     number of matching works that OpenAlex reports for the first page.
% Equations: paging stops when a page has fewer than perPage records, when
%     page * perPage reaches search.maxResultsLimit, or at maxResults.

    P = context.P;
    selectList = ['id,doi,title,publication_year,cited_by_count,type,authorships,' ...
        'primary_location,best_oa_location,biblio,abstract_inverted_index,' ...
        'primary_topic,keywords,language,is_retracted,referenced_works,related_works'];
    records = struct([]);
    % Start with no records at page 1.
    count = 0;
    page = 1;
    useSelect = true;
    % Request pages until the set has maxResults records.
    while numel(records) < maxResults
        % Request one page, with the select list unless OpenAlex rejected it.
        pageParameters = [parameters; {'per_page', perPage; 'page', page}];
        if useSelect
            pageParameters = [pageParameters; {'select', selectList}]; %#ok<AGROW>
        end
        % Send the request for the page.
        [status, text] = getText(context, 'works', pageParameters);
        if status == P.search.badRequestStatus
            % Repeat once without the select list, then report the failure.
            if ~useSelect
                fail('OpenAlex request failed (HTTP %d): %s', status, text(1:min(end, P.search.errorChars)));
            end
            useSelect = false;
            continue
        end
        % Flatten the works of the page.
        [pageRecords, pageCount] = recordsFromPage(text, origin);
        % Keep the count of matching works from the first page.
        if page == 1
            count = pageCount;
        end
        % Collect the records of the page and report the progress.
        records = joinRecords(records, pageRecords);
        logLine(context, '  page %d: %d works so far', page, numel(records));
        % Stop at a short page or at the paging limit of OpenAlex.
        if numel(pageRecords) < perPage || page * perPage >= P.search.maxResultsLimit
            break
        end
        page = page + 1;
        % Pause between two page requests.
        wait = P.search.pagePause;   % s
        context.sleep(wait);
    end
    records = records(1:min(end, maxResults));
end

function [authorId, description] = resolveAuthor(context, name)
%RESOLVEAUTHOR  Return the OpenAlex ID of the best match of a name.
%
% Inputs: context (struct); name (char), an author display name.
% Outputs: authorId (char), an address such as https://openalex.org/A1;
%     description (struct) with chosen (char) and others (cell array of
%     char), the display names.
% Equations: none.

    P = context.P;
    parameters = {'search', name; 'per_page', P.search.authorCandidates; ...
        'select', 'id,display_name,works_count,cited_by_count'};
    [status, text] = getText(context, 'authors', parameters);
    % Read the ID and the display name of each candidate.
    ids = regexp(text, '"id"\s*:\s*"([^"]*)"', 'tokens');
    names = regexp(text, '"display_name"\s*:\s*"([^"]*)"', 'tokens');
    % Report a name without a match.
    if status ~= P.search.successStatus || isempty(ids)
        fail('No OpenAlex author matches "%s".', name);
    end
    % Return the first candidate and the names of the others.
    names = cellfun(@(t) t{1}, names, 'UniformOutput', false);
    authorId = ids{1}{1};
    description = struct('chosen', names{1});
    % Store the names of the other candidates.
    description.others = names(2:end);
    logLine(context, 'Author match: %s -> %s', names{1}, authorId);
end

function new = snowballRefs(context, records)
%SNOWBALLREFS  Fetch the works cited most often by the records.
%
% Inputs: context (struct); records (struct array).
% Outputs: new (struct array) with origin snowball_refs and cited_by_set set.
% Equations: for each work W outside the set, n(W) is the number of records
%     that list W in referenced_works. The snowball.topReferences works with
%     the largest n are fetched, ties in ascending order of ID.

    P = context.P;
    have = idsOf(records);
    counts = containers.Map('KeyType', 'char', 'ValueType', 'double');
    % Count the records that cite each work outside the set.
    for k = 1:numel(records)
        references = records(k).referenced_works;
        for j = 1:numel(references)
            % Count a reference that is not a record of the set.
            reference = references{j};
            if isempty(reference) || any(strcmp(reference, have))
                continue
            end
            % Add one to the count of the reference.
            previous = 0;
            if isKey(counts, reference)
                previous = counts(reference);
            end
            % Store the new count.
            counts(reference) = previous + 1;
        end
    end
    % Rank by count, then by ID, and keep the top works.
    ranked = keys(counts);
    numbers = cell2mat(values(counts));
    [~, order] = sort(-numbers);
    % Order the IDs by falling count; equal counts stay in ascending order of ID.
    ranked = ranked(order);
    ranked = ranked(1:min(end, P.snowball.topReferences));
    logLine(context, 'snowball (references): fetching %d works', numel(ranked));
    % Fetch the ranked works in groups of snowball.idsPerRequest IDs.
    step = P.snowball.idsPerRequest;   % records
    new = struct([]);
    for start = 1:step:numel(ranked)
        % Fetch one group of IDs with one filter.
        chunk = ranked(start:min(end, start + step - 1));
        parameters = {'filter', ['openalex:' strjoin(chunk, '|')]};
        fetched = fetchWorks(context, parameters, numel(chunk), 'snowball_refs', numel(chunk));
        % Collect the fetched records.
        new = joinRecords(new, fetched);
    end
    for k = 1:numel(new)
        % Record the count of citing records in each new record.
        if isKey(counts, new(k).id)
            new(k).cited_by_set = counts(new(k).id);
        end
    end
end

function new = snowballCites(context, records)
%SNOWBALLCITES  Fetch works that cite the most-cited records.
%
% Inputs: context (struct); records (struct array).
% Outputs: new (struct array) with origin snowball_cites, without works that
%     are already in the set.
% Equations: the seeds are the snowball.seeds records with the largest
%     citation counts, ties in the order of the set. For each seed the
%     snowball.perSeed most-cited citing works are fetched.

    P = context.P;
    have = idsOf(records);
    new = struct([]);
    % Return no records for an empty set.
    if isempty(records)
        return
    end
    % Take the records with the largest citation counts as seeds.
    [~, order] = sort(-[records.citations]);
    seeds = records(order(1:min(end, P.snowball.seeds)));
    for k = 1:numel(seeds)
        % Fetch the most-cited works that cite the seed.
        parameters = {'filter', ['cites:' seeds(k).id]; 'sort', 'cited_by_count:desc'};
        perSeed = P.snowball.perSeed;   % records
        fetched = fetchWorks(context, parameters, perSeed, 'snowball_cites', perSeed);
        % Look at each fetched record.
        for j = 1:numel(fetched)
            % Keep the works that are not in the set yet.
            if ~any(strcmp(fetched(j).id, have))
                have{end+1} = fetched(j).id; %#ok<AGROW>
                new = joinRecords(new, fetched(j));
            end
        end
    end
end
