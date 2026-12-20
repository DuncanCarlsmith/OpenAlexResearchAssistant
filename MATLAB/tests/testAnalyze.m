function results = testAnalyze()
%TESTANALYZE  Tests of openAlexAnalyze with canned model replies.
%
% Kind: verification. The test 'cache file name is the SHA-256 digest'
% compares the MATLAB digest with the Python digest of the same request,
% and the Python digest is checked against the program sha256sum. No request leaves the computer. The Python file
% tests/test_analyze.py has the same tests, and both are compared with the
% files of verification/S2_reference.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    tests = {
        'screen scores and file', @screenScoresAndFile
        'screen in batches', @screenInBatches
        'second run is answered from the cache', @secondRunFromCache
        'cache file name is the SHA-256 digest', @cacheFileName
        'extract checks quotes', @extractChecksQuotes
        'extract uses the score limit', @extractUsesScoreLimit
        'long abstract is cut at a word and marked', @longAbstractCut
        'synthesis agrees with the reference', @synthesisAgrees
        'cached replies need no key', @cachedRepliesNeedNoKey
        'synthesis has its own token limit', @synthesisTokenLimit
        'cut off reply is reported and not cached', @cutOffReply
        'OpenAI-compatible provider', @openaiProvider
        'request errors', @requestErrors
        'input errors', @inputErrors
        'min score without matching records', @minScoreWithoutRecords
        'key from the environment', @keyFromEnvironment};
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
    text = fileread(fullfile(projectFolder(), 'verification', 'S2_reference', name));
end

function topic = theTopic()
% Return the topic used in the tests.
    topic = 'how sand collects at nodal lines';
end

function file = copyRecords(name)
% Copy a fixture file of records into a new temporary folder and return the path of the copy.
    if nargin < 1
        name = 'records.jsonl';
    end
    folder = tempname();
    mkdir(folder);
    file = fullfile(folder, name);
    copyfile(fullfile(projectFolder(), 'shared', 'test_fixtures', name), file);
end

function P = wholeSet()
% Return parameters with all five fixture records in one screening request.
    P = defaultParameters();
    P.screen.batchSize = 5;
end

function state = newState(first, replies)
% Return a handle object with the request log, the queued replies, the fixture names and the waits.
    state = containers.Map('KeyType', 'char', 'ValueType', 'any');
    state('log') = {};
    state('queue') = first;
    state('waits') = [];
    names = struct('screen', 'model_screen.json', 'extract', 'model_extract.json', 'synthesize', 'model_synthesize.json');
    for k = 1:2:numel(replies)
        names.(replies{k}) = replies{k+1};
    end
    state('names') = names;
end

function [status, reply] = cannedModel(state, address, headerNames, headerValues, body)
% Answer a model request from the queued replies, then from the fixture files.
    state('log') = [state('log') {struct('address', address, 'names', {headerNames}, 'values', {headerValues}, 'body', body)}];
    queue = state('queue');
    if ~isempty(queue)
        status = queue{1}{1};
        reply = queue{1}{2};
        state('queue') = queue(2:end);
        return
    end
    % Choose the fixture from the first words of the user prompt.
    status = 200;
    names = state('names');
    prompt = body.messages{end}.content;
    if strncmp(prompt, 'Topic of interest:', numel('Topic of interest:'))
        reply = fixture(names.screen);
    elseif strncmp(prompt, 'Title:', numel('Title:'))
        reply = fixture(names.extract);
    else
        reply = fixture(names.synthesize);
    end
end

function recordWait(state, seconds)
% Record a requested wait without waiting.
    state('waits') = [state('waits') seconds];
end

function [out, state] = runTask(records, task, first, replies, varargin)
% Run a quiet analysis against the canned model. Later options replace the defaults.
    state = newState(first, replies);
    defaults = {'Parameters', wholeSet(), 'Topic', theTopic(), 'Model', 'test-model', 'ApiKey', 'TESTKEY'};
    out = openAlexAnalyze(records, 'Task', task, 'Verbose', false, ...
        'Transport', @(address, names, values, body, timeout) cannedModel(state, address, names, values, body), ...
        'Sleep', @(seconds) recordWait(state, seconds), defaults{:}, varargin{:});
end

function expectError(message, records, task, first, replies, varargin)
% Check that an analysis stops with exactly the given message.
    try
        runTask(records, task, first, replies, varargin{:});
    catch err
        assert(strcmp(err.message, message), ['wrong message: ' err.message]);
        return
    end
    error('The analysis did not stop with an error.');
end

function dump = screenDump(records)
% Return the lines "id.score", "id.reason" and "id.basis" of each record.
    dump = '';
    for k = 1:numel(records)
        screen = records{k}.llm.screen;
        score = 'null';
        if ~isnan(screen.score)
            score = sprintf('%g', screen.score);
        end
        dump = [dump sprintf('%s.score=%s\n%s.reason=%s\n%s.basis=%s\n', records{k}.id, score, ...
            records{k}.id, screen.reason, records{k}.id, screen.basis)]; %#ok<AGROW>
    end
end

function dump = extractDump(records)
% Return the extracted texts and the checked quantities of each record.
    dump = '';
    words = {'false', 'true'};
    for k = 1:numel(records)
        id = records{k}.id;
        if ~(isfield(records{k}, 'llm') && isfield(records{k}.llm, 'extract'))
            dump = [dump sprintf('%s.extract=none\n', id)]; %#ok<AGROW>
            continue
        end
        extract = records{k}.llm.extract;
        dump = [dump sprintf('%s.system_studied=%s\n%s.key_result=%s\n', id, extract.system_studied, id, extract.key_result)]; %#ok<AGROW>
        for q = 1:numel(extract.quantities)
            quantity = extract.quantities{q};
            dump = [dump sprintf('%s.quantity=%s|%s|%s\n', id, quantity.name, quantity.value, ...
                words{quantity.quote_verified + 1})]; %#ok<AGROW>
        end
    end
end

function text = withoutTimeLine(markdown)
% Return a synthesis without its line "> Generated (UTC): ...".
    lines = regexp(markdown, '\n', 'split');
    keep = cellfun(@isempty, regexp(lines, '^> Generated \(UTC\):', 'once'));
    text = strjoin(lines(keep), sprintf('\n'));
end

function text = promptsSent(log)
% Return the user prompts of the logged requests, separated by a rule.
    prompts = cellfun(@(entry) entry.body.messages{end}.content, log, 'UniformOutput', false);
    text = [strjoin(prompts, sprintf('\n=====\n')) sprintf('\n')];
end

function screenScoresAndFile()
% Test: screen scores and file.
    [out, state] = runTask(copyRecords(), 'screen', {}, {});
    scores = cellfun(@(r) r.llm.screen.score, out.records);
    assert(isequaln(scores, [4 2 5 NaN NaN]), 'scores');
    assert(strcmp(out.records{2}.llm.screen.basis, 'title_only'), 'basis of W2');
    assert(strcmp(out.records{5}.llm.screen.reason, 'no answer returned for this record'), 'reason of W5');
    assert(out.calls == 1, 'number of requests');
    assert(~isempty(regexp(out.file, 'records\.screen\.jsonl$', 'once')) && exist(out.file, 'file') > 0, 'output file');
    assert(strcmp(screenDump(out.records), reference('screen_dump.txt')), 'screening differs from the reference');
    log = state('log');
    assert(strcmp(log{1}.address, 'https://api.anthropic.com/v1/messages'), 'address');
    assert(strcmp(log{1}.values{strcmp(log{1}.names, 'x-api-key')}, 'TESTKEY'), 'key header');
end

function screenInBatches()
% Test: screen in batches.
    P = wholeSet();
    P.screen.batchSize = 2;
    out = runTask(copyRecords(), 'screen', {}, {}, 'Parameters', P);
    assert(out.calls == 3, 'number of requests');
end

function secondRunFromCache()
% Test: second run is answered from the cache.
    file = copyRecords();
    first = runTask(file, 'screen', {}, {});
    second = runTask(file, 'screen', {}, {});
    assert(first.calls == 1 && second.calls == 0, 'requests of the first and the second run');
end

function cacheFileName()
    % Screen the first record alone and compare the name of the cache file with the name that
    % Python wrote for the same request. The Python digest function is checked against sha256sum.
    file = copyRecords();
    cache = fullfile(fileparts(file), 'cache');
    out = runTask(file, 'screen', {}, {}, 'CacheFolder', cache, 'Limit', 1);
    listing = dir(fullfile(cache, '*.txt'));
    assert(out.calls == 1 && numel(listing) == 1, 'one cache file');
    assert(strcmp(listing(1).name, strtrim(reference('cache_name_screen_one.txt'))), ['cache file name: ' listing(1).name]);
end

function extractChecksQuotes()
% Test: extract checks quotes.
    screened = runTask(copyRecords(), 'screen', {}, {});
    out = runTask(screened.file, 'extract', {}, {}, 'Hint', 'plate size');
    assert(out.calls == 2, 'number of requests');
    quantities = out.records{1}.llm.extract.quantities;
    assert(quantities{1}.quote_verified && ~quantities{2}.quote_verified, 'quote verification');
    assert(~isfield(out.records{2}.llm, 'extract'), 'W2 has no extraction');
    assert(~isempty(regexp(out.file, 'records\.screen\.extract\.jsonl$', 'once')), 'output file');
    assert(strcmp(extractDump(out.records), reference('extract_dump.txt')), 'extraction differs from the reference');
end

function extractUsesScoreLimit()
    % Scores 4, 2, 5 and two without a score. W1, W3 and W4 have an abstract.
    screened = runTask(copyRecords(), 'screen', {}, {});
    out = runTask(screened.file, 'extract', {}, {});
    assert(~isfield(out.records{4}.llm, 'extract'), 'W4 has no extraction');
    out = runTask(screened.file, 'extract', {}, {}, 'MinScore', 0, 'CacheFolder', '');
    assert(out.calls == 3, 'requests with the limit 0');
    out = runTask(screened.file, 'extract', {}, {}, 'MinScore', 5, 'CacheFolder', '');
    assert(out.calls == 1, 'requests with the limit 5');
    out = runTask(copyRecords(), 'extract', {}, {}, 'CacheFolder', '');
    assert(out.calls == 3, 'requests for records without scores');
    expectError('No record has a screening score of at least 6.', screened.file, 'extract', {}, {}, 'MinScore', 6);
end

function longAbstractCut()
% Test: long abstract is cut at a word and marked.
    P = wholeSet();
    P.synthesize.abstractChars = 100;
    [~, state] = runTask(copyRecords('records_long.jsonl'), 'synthesize', {}, {}, 'Parameters', P);
    prompt = promptsSent(state('log'));
    mark = ' [abstract cut by the program at 100 characters]';
    assert(~isempty(strfind(prompt, ['and collects along the' mark])), 'cut at a word'); %#ok<STREMP>
    assert(~isempty(strfind(prompt, [sprintf('\n') repmat('x', 1, 100) mark])), 'cut at the limit'); %#ok<STREMP>
    assert(strcmp(prompt, reference('prompt_cut.txt')), 'prompt differs from the reference');
end

function synthesisAgrees()
% Test: synthesis agrees with the reference.
    [screened, s1] = runTask(copyRecords(), 'screen', {}, {});
    [extracted, s2] = runTask(screened.file, 'extract', {}, {}, 'Hint', 'plate size');
    [out, s3] = runTask(extracted.file, 'synthesize', {}, {});
    assert(isequal(out.unknown, {'W999'}), 'unknown IDs');
    assert(~out.cutOff, 'cutOff');
    assert(strcmp(withoutTimeLine(out.text), reference('synthesize.md')), 'synthesis differs from the reference');
    assert(strcmp(fileread(out.file), out.text), 'file differs from the text');
    log = [s1('log') s2('log') s3('log')];
    assert(strcmp(promptsSent(log), reference('prompts_sent.txt')), 'prompts differ from the reference');
    % The HTML page beside the Markdown file agrees with the reference page, apart from the time line.
    lines = regexp(fileread(out.html), '\n', 'split');
    keep = cellfun(@isempty, regexp(lines, '^Generated \(UTC\):', 'once'));
    page = strjoin(lines(keep), sprintf('\n'));
    expected = fileread(fullfile(projectFolder(), 'verification', 'S3_reference', 'synthesize.html'));
    assert(~isempty(regexp(out.html, '\.synthesize\.html$', 'once')), 'name of the page');
    assert(strcmp(page, expected), 'page differs from the reference');
end

function synthesisTokenLimit()
% Test: synthesis has its own token limit.
    [screened, s1] = runTask(copyRecords(), 'screen', {}, {});
    [~, s2] = runTask(screened.file, 'synthesize', {}, {});
    log = [s1('log') s2('log')];
    assert(isequal(cellfun(@(entry) entry.body.max_tokens, log), [3000 8000]), 'token limits of the two requests');
end

function cachedRepliesNeedNoKey()
% Test: cached replies need no key.
    file = copyRecords();
    runTask(file, 'screen', {}, {});
    again = openAlexAnalyze(file, 'Task', 'screen', 'Topic', theTopic(), 'Model', 'test-model', 'ApiKey', '', ...
        'Parameters', wholeSet(), 'Verbose', false);
    assert(again.calls == 0, 'requests of the run without a key');
    try
        openAlexAnalyze(file, 'Task', 'screen', 'Topic', theTopic(), 'Model', 'test-model', 'ApiKey', '', ...
            'Parameters', wholeSet(), 'CacheFolder', '', 'Verbose', false);
    catch err
        expected = 'No API key for the provider "anthropic". Set the environment variable ANTHROPIC_API_KEY.';
        assert(strcmp(err.message, expected), ['wrong message: ' err.message]);
        return
    end
    error('The analysis did not stop with an error.');
end

function cutOffReply()
% Test: cut off reply is reported and not cached.
    file = copyRecords();
    replies = {'synthesize', 'model_synthesize_cut.json'};
    out = runTask(file, 'synthesize', {}, replies);
    assert(out.cutOff, 'cutOff');
    assert(~isempty(strfind(out.text, '> Reply cut off at the token limit: yes.')), 'provenance line'); %#ok<STREMP>
    again = runTask(file, 'synthesize', {}, replies);
    assert(again.calls == 1, 'a cut off reply was cached');
    expectError(['The model reply contained no valid JSON. The reply was cut off at the token limit ' ...
        'of 3000 tokens. Raise llm.maxTokens or lower screen.batchSize.'], file, 'screen', {}, ...
        {'screen', 'model_screen_cut.json'});
end

function openaiProvider()
% Test: OpenAI-compatible provider.
    [out, state] = runTask(copyRecords(), 'screen', {}, {'screen', 'model_screen_openai.json'}, 'Provider', 'openai');
    log = state('log');
    assert(out.records{3}.llm.screen.score == 5, 'score of W3');
    assert(strcmp(log{1}.address, 'https://api.openai.com/v1/chat/completions'), 'address');
    assert(strcmp(log{1}.values{strcmp(log{1}.names, 'Authorization')}, 'Bearer TESTKEY'), 'key header');
    assert(strcmp(log{1}.body.messages{1}.role, 'system'), 'first message');
end

function requestErrors()
% Test: request errors.
    file = copyRecords();
    [out, state] = runTask(file, 'screen', {{529, 'overloaded'}}, {});
    assert(out.calls == 1 && numel(state('log')) == 2 && isequal(state('waits'), 2), 'repeat after status 529');
    expectError('Model request failed (HTTP 401): bad key [key removed]', file, 'screen', ...
        {{401, 'bad key TESTKEY'}}, {}, 'CacheFolder', '');
end

function inputErrors()
% Test: input errors.
    file = copyRecords();
    expectError('Task must be one of: screen, extract, synthesize.', file, 'rank', {}, {});
    expectError('Give a topic with at least 3 letters or digits for the task "screen".', file, 'screen', {}, {}, 'Topic', '...');
    expectError('Give a topic with at least 3 letters or digits for the task "synthesize".', file, 'synthesize', {}, {}, 'Topic', '');
    expectError('No records to analyze.', file, 'screen', {}, {}, 'Limit', 0);
    expectError('Provider must be one of: anthropic, openai.', file, 'screen', {}, {}, 'Provider', 'other');
    expectError(['No model set. Pass a model name, or set the environment variable ' ...
        'OPENALEX_RESEARCH_ASSISTANT_MODEL.'], file, 'screen', {}, {}, 'Model', '');
end

function minScoreWithoutRecords()
% Test: min score without matching records.
    screened = runTask(copyRecords(), 'screen', {}, {});
    expectError('No record has a screening score of at least 6.', screened.file, 'synthesize', {}, {}, 'MinScore', 6);
end

function keyFromEnvironment()
    % A search without the ApiKey option takes the key from the environment.
    previous = getenv('OPENALEX_API_KEY');
    setenv('OPENALEX_API_KEY', ' abc123 ');
    log = containers.Map('KeyType', 'char', 'ValueType', 'any');
    log('address') = '';
    try
        openAlexSearch('x', 'Verbose', false, 'Sleep', @(s) 0, ...
            'Transport', @(address, timeout) keepAddress(log, address));
    catch err
        setenv('OPENALEX_API_KEY', previous);
        rethrow(err);
    end
    setenv('OPENALEX_API_KEY', previous);
    assert(~isempty(regexp(log('address'), '&api_key=abc123$', 'once')), ['address: ' log('address')]);
end

function [status, text] = keepAddress(log, address)
% Keep the requested address and answer with an empty page.
    log('address') = address;
    status = 200;
    text = fixture('empty.json');
end
