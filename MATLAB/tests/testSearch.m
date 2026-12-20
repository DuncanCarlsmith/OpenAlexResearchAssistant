function results = testSearch()
%TESTSEARCH  Tests of openAlexSearch with canned OpenAlex replies.
%
% Kind: verification, except 'metrics agree with hand calculation', which is
% a validation test against values computed by hand from the definitions of
% the h and g indices (Hirsch 2005; Egghe 2006). No request leaves the
% computer. The Python file tests/test_search.py has the same tests, and both
% are compared with the files of verification/S1_reference.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    tests = {
        'paging collects all records', @pagingCollectsAll
        'record fields', @recordFields
        'max results truncates', @maxResultsTruncates
        'page is no larger than the number wanted', @pageNoLargerThanWanted
        'papers table in MATLAB', @papersTable
        'filter', @filterText
        'author search resolves the name', @authorSearch
        'metrics agree with hand calculation', @metricsByHand
        'topic search has no indices', @topicHasNoIndices
        'snowball adds references and citing works', @snowballBoth
        'fields choose the search parameter', @fieldsChooseParameter
        'semantic search sends one request', @semanticOneRequest
        'semantic search applies the citation limit itself', @semanticCitationLimit
        'both modes are merged', @bothModesMerged
        'several queries are merged', @severalQueries
        'request is repeated after status 429', @repeatAfter429
        'refused request and key removal', @refusedAndKeyRemoval
        'select list is dropped after status 400', @selectDropped
        'input errors', @inputErrors
        'export files agree with the reference', @exportFiles};
    results = struct('name', {}, 'passed', {}, 'message', {});
    for k = 1:size(tests, 1)
        results(end+1) = runOne(tests{k, 1}, tests{k, 2}); %#ok<AGROW>
    end
end

function r = runOne(name, test)
% Run one test function and record whether it raised an error.
    r = struct('name', name, 'passed', true, 'message', '');
    try
        test();
    catch err
        r.passed = false;
        r.message = err.message;
    end
end

function folder = projectFolder()
% Return the project folder, two levels above this file.
    folder = fileparts(fileparts(fileparts(mfilename('fullpath'))));
end

function text = fixture(name)
% Return the text of one fixture file.
    text = fileread(fullfile(projectFolder(), 'shared', 'test_fixtures', name));
end

function text = reference(name)
% Return the text of one reference file.
    text = fileread(fullfile(projectFolder(), 'verification', 'S1_reference', name));
end

function state = newState(first)
% Return a handle object that holds the request log, the queued replies and the waits.
    state = containers.Map('KeyType', 'char', 'ValueType', 'any');
    state('log') = {};
    state('queue') = first;
    state('waits') = [];
end

function [status, text] = cannedTransport(state, address)
% Answer a request from the queued replies, then from the fixture files.
    state('log') = [state('log') {address}];
    queue = state('queue');
    if ~isempty(queue)
        status = queue{1}{1};
        text = queue{1}{2};
        state('queue') = queue(2:end);
        return
    end
    % Choose the fixture from the endpoint, the filter and the page number.
    status = 200;
    if ~isempty(strfind(address, '/authors?')) %#ok<STREMP>
        text = fixture('authors.json');
    elseif ~isempty(strfind(address, 'filter=openalex%3A')) %#ok<STREMP>
        text = fixture('works_refs.json');
    elseif ~isempty(strfind(address, 'filter=cites%3A')) %#ok<STREMP>
        text = fixture('works_cites.json');
    elseif ~isempty(strfind(address, 'search.semantic=')) %#ok<STREMP>
        text = fixture('works_semantic.json');
    else
        page = regexp(address, '[?&]page=(\d+)', 'tokens', 'once');
        name = 'empty.json';
        if any(strcmp(page{1}, {'1', '2', '3'}))
            name = ['works_page' page{1} '.json'];
        end
        text = fixture(name);
    end
end

function recordWait(state, seconds)
% Record a requested wait without waiting.
    state('waits') = [state('waits') seconds];
end

function P = smallPages()
% Return parameters with two records per page and small snowball limits.
    P = defaultParameters();
    P.search.perPage = 2;
    P.snowball.topReferences = 2;
    P.snowball.seeds = 1;
end

function [out, state] = runSearch(query, first, varargin)
% Run a quiet search against the canned transport.
    state = newState(first);
    out = openAlexSearch(query, 'Parameters', smallPages(), 'ApiKey', '', 'NowYear', 2026, ...
        'Verbose', false, 'Transport', @(address, timeout) cannedTransport(state, address), ...
        'Sleep', @(seconds) recordWait(state, seconds), varargin{:});
end

function expectError(message, query, first, varargin)
% Check that a search stops with exactly the given message.
    try
        runSearch(query, first, varargin{:});
    catch err
        assert(strcmp(err.message, message), ['wrong message: ' err.message]);
        return
    end
    error('The search did not stop with an error.');
end

function dump = recordsDump(records)
% Return one line "id.field=value" per field of each record.
    rows = readFieldNames();
    dump = '';
    for k = 1:numel(records)
        for j = 1:numel(rows)
            value = records(k).(rows{j});
            % Join a list with "; " and write a logical value as true or false.
            if iscell(value)
                text = strjoin(value(:)', '; ');
            elseif islogical(value)
                words = {'false', 'true'};
                text = words{value + 1};
            elseif isnumeric(value)
                text = sprintf('%d', value);
            else
                text = value;
            end
            dump = [dump sprintf('%s.%s=%s\n', records(k).id, rows{j}, text)]; %#ok<AGROW>
        end
    end
end

function names = readFieldNames()
% Return the record field names, the first column of shared/record_fields.csv.
    lines = regexp(fileread(fullfile(projectFolder(), 'shared', 'record_fields.csv')), '\r?\n', 'split');
    lines = lines(~cellfun(@isempty, lines));
    names = regexp(lines(2:end), '^[^,]*', 'match', 'once');
end

function text = reference4(name)
% Return the text of one reference file of Stage S4.
    text = fileread(fullfile(projectFolder(), 'verification', 'S4_reference', name));
end

function fieldsChooseParameter()
% Test: fields choose the search parameter.
    fields = {'title_abstract_keywords', 'title_abstract', 'title', 'all'};
    names = {'search.title_abstract_keywords', 'search.title_and_abstract', 'search.title', 'search'};
    for k = 1:numel(fields)
        [out, state] = runSearch('Chladni plate', {}, 'Fields', fields{k});
        log = state('log');
        assert(~isempty(strfind(log{1}, ['/works?' names{k} '=Chladni%20plate&'])), ['address: ' log{1}]); %#ok<STREMP>
        assert(strcmp(out.search.fields, fields{k}), 'fields of the search');
    end
    [out, state] = runSearch('Chladni plate', {});
    log = state('log');
    assert(strcmp(out.search.fields, 'title_abstract_keywords'), 'default fields');
    assert(~isempty(strfind(log{1}, '/works?search.title_abstract_keywords=')), 'default parameter'); %#ok<STREMP>
end

function semanticOneRequest()
% Test: semantic search sends one request.
    state = newState({});
    out = openAlexSearch('how sand collects', 'Mode', 'semantic', 'FromYear', 2000, 'ToYear', 2020, 'WorkType', 'article', ...
        'ApiKey', '', 'NowYear', 2026, 'Verbose', false, ...
        'Transport', @(address, timeout) cannedTransport(state, address), 'Sleep', @(seconds) recordWait(state, seconds));
    log = state('log');
    start = ['https://api.openalex.org/works?search.semantic=how%20sand%20collects' ...
        '&filter=publication_year%3A%3E1999%2Cpublication_year%3A%3C2021%2Ctype%3Aarticle&per_page=50&page=1&select=id%2C'];
    assert(numel(log) == 1 && strncmp(log{1}, start, numel(start)), ['address: ' log{1}]);
    assert(isequal(state('waits'), 1.1), 'pause before the request');
    assert(isequal({out.records.id}, {'W3', 'W30'}) && all(strcmp({out.records.origin}, 'semantic')), 'records');
    assert(strcmp(out.search.mode, 'semantic') && strcmp(out.search.semantic_query, 'how sand collects'), 'search');
end

function semanticCitationLimit()
% Test: semantic search applies the citation limit itself.
    [out, state] = runSearch('Chladni plate', {}, 'Mode', 'semantic', 'MinCitations', 3);
    log = state('log');
    assert(isempty(strfind(log{1}, 'filter=')), 'no filter is sent'); %#ok<STREMP>
    assert(isequal({out.records.id}, {'W30'}), 'records above the limit');
end

function bothModesMerged()
% Test: both modes are merged.
    [out, state] = runSearch('Chladni plate', {}, 'Mode', 'both', 'SemanticQuery', 'how sand collects on a plate');
    log = state('log');
    assert(isequal({out.records.id}, {'W1', 'W2', 'W3', 'W4', 'W5', 'W30'}), 'record IDs');
    assert(isequal({out.records.origin}, {'search', 'search', 'search semantic', 'search', 'search', 'semantic'}), 'origins');
    assert(strcmp([strjoin(log, sprintf('\n')) sprintf('\n')], reference4('both_addresses.txt')), 'addresses differ');
    assert(strcmp(recordsDump(out.records), reference4('both_dump.txt')), 'records differ from the reference');
end

function severalQueries()
% Test: several queries are merged.
    [out, state] = runSearch({'Chladni plate', ' ', 'sand figures'}, {});
    log = state('log');
    assert(isequal({out.records.id}, {'W1', 'W2', 'W3', 'W4', 'W5'}), 'record IDs');
    assert(isequal(out.search.queries, {'Chladni plate', 'sand figures'}), 'queries');
    assert(strcmp(out.search.query, 'Chladni plate | sand figures') && out.search.total_matching == 10, 'search');
    assert(sum(~cellfun(@isempty, strfind(log, 'sand%20figures'))) == 3, 'requests of the second query');
end

function pagingCollectsAll()
% Test: paging collects all records.
    [out, state] = runSearch('Chladni plate', {});
    assert(isequal({out.records.id}, {'W1', 'W2', 'W3', 'W4', 'W5'}), 'record IDs');
    assert(numel(state('log')) == 3, 'number of requests');
    assert(out.search.total_matching == 5, 'total_matching');
end

function recordFields()
% Test: record fields.
    out = runSearch('Chladni plate', {});
    r = out.records;
    assert(strcmp(r(1).abstract, 'Sagnac loops are-great "quoted" {brace} loops x A&B'), ['abstract: ' r(1).abstract]);
    assert(strcmp(r(1).doi, '10.1000/abc'), 'doi');
    assert(strcmp(r(1).oa_url, 'https://example.org/1.pdf'), 'oa_url of W1');
    assert(isequal(r(1).referenced_works, {'W10', 'W11'}), 'referenced_works');
    assert(~r(2).has_abstract && isempty(r(2).authors), 'W2 without abstract and authors');
    assert(r(3).is_retracted, 'W3 retracted');
    assert(strcmp(r(4).oa_url, 'https://example.org/4'), 'oa_url of W4');
    assert(r(5).year == 0, 'year of W5');
end

function maxResultsTruncates()
% Test: max results truncates.
    [out, state] = runSearch('Chladni plate', {}, 'MaxResults', 3);
    assert(isequal({out.records.id}, {'W1', 'W2', 'W3'}), 'record IDs');
    assert(numel(state('log')) == 2, 'number of requests');
end

function pageNoLargerThanWanted()
% Test: page is no larger than the number wanted.
    [out, state] = runSearch('Chladni plate', {}, 'MaxResults', 1);
    log = state('log');
    assert(numel(out.records) == 1, 'number of records');
    assert(~isempty(strfind(log{1}, '&per_page=1&')), ['address: ' log{1}]); %#ok<STREMP>
end

function papersTable()
    % MATLAB returns the records also as a table. Octave has no table type, so the test ends there.
    if exist('OCTAVE_VERSION', 'builtin') > 0
        return
    end
    out = runSearch('Chladni plate', {});
    assert(istable(out.papers) && height(out.papers) == 5, 'table with five rows');
    assert(isequal(out.papers.id', {out.records.id}), 'IDs of the table');
    assert(out.papers.year(1) == 2019 && iscell(out.papers.authors), 'columns year and authors');
    single = runSearch('Chladni plate', {}, 'MaxResults', 1);
    assert(height(single.papers) == 1, 'table with one row');
end

function filterText()
% Test: filter.
    out = runSearch('Chladni plate', {}, 'FromYear', 2015, 'ToYear', 2020, 'MinCitations', 10, ...
        'WorkType', 'article', 'Orcid', 'https://orcid.org/0000-0002-1825-0097');
    expected = ['from_publication_date:2015-01-01,to_publication_date:2020-12-31,' ...
        'cited_by_count:>10,type:article,' ...
        'authorships.author.orcid:https://orcid.org/0000-0002-1825-0097'];
    assert(strcmp(out.search.filter, expected), ['filter: ' out.search.filter]);
end

function authorSearch()
% Test: author search resolves the name.
    [out, state] = runSearch('', {}, 'Author', 'Ada Lovelace');
    log = state('log');
    assert(~isempty(strfind(log{1}, '/authors?search=Ada%20Lovelace&per_page=5')), ['address: ' log{1}]); %#ok<STREMP>
    assert(strcmp(out.search.filter, 'authorships.author.id:https://openalex.org/A1'), 'filter');
    assert(strcmp(out.search.author.chosen, 'Ada Lovelace'), 'chosen author');
    assert(isequal(out.search.author.others, {'Ada B. Lovelace'}), 'other authors');
end

function metricsByHand()
    % Citations 120, 50, 3, 3, 0: h = 3, with the third count equal to its rank, and g = 5;
    % first year 1998 and current year 2026, so 176 / 29 per year.
    out = runSearch('', {}, 'Author', 'Ada Lovelace');
    m = out.metrics;
    assert(isequal([m.papers m.citations m.h_index m.g_index], [5 176 3 5]), 'counts and indices');
    assert(strcmp(m.scope, 'author'), 'scope');
    assert(abs(m.cites_per_paper - 35.2) < 1e-12, 'cites_per_paper');
    assert(abs(m.cites_per_year - 176 / 29) < 1e-12, 'cites_per_year');
end

function topicHasNoIndices()
% Test: topic search has no indices.
    out = runSearch('Chladni plate', {});
    assert(strcmp(out.metrics.scope, 'topic'), 'scope');
    assert(~isfield(out.metrics, 'h_index') && ~isfield(out.metrics, 'g_index'), 'indices present');
end

function snowballBoth()
% Test: snowball adds references and citing works.
    [out, state] = runSearch('Chladni plate', {}, 'Snowball', 'both');
    r = out.records;
    assert(isequal({r.id}, {'W1', 'W2', 'W3', 'W4', 'W5', 'W10', 'W11', 'W20'}), 'record IDs');
    assert(r(6).cited_by_set == 3 && r(7).cited_by_set == 2, 'cited_by_set');
    assert(strcmp(r(6).origin, 'snowball_refs') && strcmp(r(8).origin, 'snowball_cites'), 'origin');
    log = state('log');
    addresses = sprintf('%s\n', log{:});
    expected = reference('addresses.txt');
    assert(strcmp(addresses, expected), 'requested addresses differ from the reference');
    assert(strcmp(recordsDump(r), reference('records_dump.txt')), 'records differ from the reference');
end

function repeatAfter429()
% Test: request is repeated after status 429.
    [out, state] = runSearch('x', {{429, 'slow down'}});
    log = state('log');
    waits = state('waits');
    assert(numel(out.records) == 5, 'number of records');
    assert(waits(1) == 2, 'first wait');
    assert(strcmp(log{1}, log{2}), 'repeated address');
end

function refusedAndKeyRemoval()
% Test: refused request and key removal.
    expectError(['OpenAlex refused the request (HTTP 403). Set a free API key from ' ...
        'openalex.org in the environment variable OPENALEX_API_KEY.'], 'x', {{403, 'forbidden'}});
    expectError('OpenAlex request failed (HTTP 500): error at api_key=[key removed]', 'x', ...
        {{500, 'error at api_key=SECRETKEY'}}, 'ApiKey', 'SECRETKEY');
end

function selectDropped()
% Test: select list is dropped after status 400.
    [out, state] = runSearch('Chladni plate', {{400, 'bad select'}});
    log = state('log');
    assert(numel(out.records) == 5, 'number of records');
    assert(~isempty(strfind(log{1}, '&select=')) && isempty(strfind(log{2}, '&select=')), 'select list'); %#ok<STREMP>
end

function inputErrors()
% Test: input errors.
    expectError('Give a query, an author, or an ORCID.', '', {});
    expectError('Snowball must be one of: none, refs, cites, both.', 'x', {}, 'Snowball', 'all');
    expectError('Mode must be one of: keyword, semantic, both.', 'x', {}, 'Mode', 'fuzzy');
    expectError('Fields must be one of: title_abstract_keywords, title_abstract, title, all.', 'x', {}, 'Fields', 'body');
    expectError('A semantic search needs a query.', '', {}, 'Author', 'Ada Lovelace', 'Mode', 'semantic');
    expectError('A semantic search cannot be limited by ORCID. Give the author name.', 'x', {}, 'Mode', 'both', ...
        'Orcid', '0000-0001-2345-6789');
    expectError('OpenAlex reply was not valid JSON.', 'x', {{200, 'not json'}});
    expectError('No OpenAlex author matches "Nobody".', '', {{200, fixture('empty.json')}}, 'Author', 'Nobody');
end

function exportFiles()
    % Export the snowball search into a temporary folder.
    folder = tempname();
    mkdir(folder);
    base = fullfile(folder, 'example');
    out = runSearch('Chladni plate', {}, 'Snowball', 'both', 'Export', base);
    endings = {'.bib', '.ris', '.csv', '_refs.txt'};
    for k = 1:numel(endings)
        % Compare the bytes of each file with the reference written by Python.
        mine = readBytes([base endings{k}]);
        theirs = readBytes(fullfile(projectFolder(), 'verification', 'S1_reference', ['example' endings{k}]));
        assert(isequal(mine, theirs), ['file ' endings{k} ' differs from the reference']);
    end
    % Decode the JSON lines and compare them with the records.
    lines = regexp(fileread([base '.jsonl']), '\r?\n', 'split');
    lines = lines(~cellfun(@isempty, lines));
    decoded = cellfun(@jsondecode, lines, 'UniformOutput', false);
    assert(strcmp(recordsDump([decoded{:}]), recordsDump(out.records)), 'JSON lines differ from the records');
    % Check the manifest.
    manifest = jsondecode(fileread([base '.manifest.json']));
    assert(manifest.record_count == 8 && manifest.records_with_abstract == 4, 'manifest counts');
    assert(strcmp(manifest.search.snowball, 'both'), 'manifest search');
    assert(numel(manifest.guidance_for_models) == 4, 'manifest guidance');
    assert(isfield(manifest.fields, 'cited_by_set'), 'manifest fields');
end

function bytes = readBytes(file)
% Return the bytes of a file as a row of uint8.
    fid = fopen(file, 'r');
    bytes = fread(fid, Inf, 'uint8=>uint8')';
    fclose(fid);
end
