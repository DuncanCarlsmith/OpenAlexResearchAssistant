function results = testLive()
%TESTLIVE  Tests of openAlexSearch against the live OpenAlex service.
%
% Kind: validation. The requests go to OpenAlex itself, so the tests check
% that the service accepts each form of request that the package sends. A
% test is marked as skipped where OpenAlex cannot be reached or refuses the
% request for lack of a key or of budget. One run sends
% seven requests. The Python file tests/test_live.py has the same tests.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    tests = {
        'live: narrower fields match fewer works', @narrowerFields
        'live: semantic search with default size and years', @semanticDefaultSize
        'live: both modes give one set without duplicates', @bothModes};
    results = struct('name', {}, 'passed', {}, 'message', {});
    for k = 1:size(tests, 1)
        results(end+1) = runOne(tests{k, 1}, tests{k, 2}); %#ok<AGROW>
    end
end

function r = runOne(name, test)
% Run one test function and record whether it raised an error or was skipped.
    r = struct('name', name, 'passed', true, 'message', '');
    try
        test();
    catch err
        notReached = 'OpenAlex request failed (HTTP 0)';
        refused = 'OpenAlex refused the request';
        if strncmp(err.message, notReached, numel(notReached)) || strncmp(err.message, refused, numel(refused))
            % Mark a test as skipped where OpenAlex was not reached or refused the request. Any other error is a failure.
            r.message = ['skipped: ' err.message];
        else
            r.passed = false;
            r.message = err.message;
        end
    end
end

function text = theQuery()
% Return the keyword query of the tests.
    text = 'Chladni plate';
end

function text = theSentence()
% Return the sentence of the semantic searches.
    text = 'how sand and powder form Chladni figures on vibrating plates';
end

function narrowerFields()
% Test: narrower fields match fewer works.
    fields = {'all', 'title_abstract_keywords', 'title_abstract', 'title'};
    counts = zeros(1, numel(fields));
    for k = 1:numel(fields)
        out = openAlexSearch(theQuery(), 'MaxResults', 1, 'Fields', fields{k}, 'Verbose', false);
        counts(k) = out.search.total_matching;
    end
    assert(issorted(fliplr(counts)), sprintf('counts: %s', mat2str(counts)));
    assert(counts(end) > 0 && counts(1) > counts(end), sprintf('counts: %s', mat2str(counts)));
end

function semanticDefaultSize()
% Test: semantic search with default size and years.
    out = openAlexSearch(theSentence(), 'Mode', 'semantic', 'FromYear', 1800, 'ToYear', 2020, 'Verbose', false);
    years = [out.records.year];
    assert(numel(out.records) > 0 && numel(out.records) <= 50, 'number of records');
    assert(all(strcmp({out.records.origin}, 'semantic')), 'origins');
    assert(all(years >= 1800 & years <= 2020), 'years');
end

function bothModes()
% Test: both modes give one set without duplicates.
    out = openAlexSearch(theQuery(), 'Mode', 'both', 'SemanticQuery', theSentence(), 'MaxResults', 5, 'Verbose', false);
    ids = {out.records.id};
    assert(numel(unique(ids)) == numel(ids), 'duplicate records');
    assert(numel(ids) >= 5 && numel(ids) <= 10, 'number of records');
    assert(all(ismember({out.records.origin}, {'search', 'semantic', 'search semantic'})), 'origins');
end
