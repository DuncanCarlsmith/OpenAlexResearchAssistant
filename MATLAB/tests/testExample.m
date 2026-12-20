function results = testExample()
%TESTEXAMPLE  Replay of the shipped Chladni example from its saved model replies.
%
% Kind: validation. The example was made in MATLAB with live requests to
% OpenAlex and to a model. The replay sends no request and needs no key, so
% the test fails where a prompt of the package no longer agrees, byte for
% byte, with the prompt that was sent when the example was made. After a
% change of a prompt, of the record fields or of the text sent to the model,
% run examples/chladni/makeChladniExample.m again. The Python file
% tests/test_example.py has the same test.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    results = struct('name', 'example: replay sends no request and gives the shipped overview', ...
        'passed', true, 'message', '');
    try
        replayExample();
    catch err
        results.passed = false;
        results.message = err.message;
    end
end

function text = withoutTimeLine(text)
% Return a synthesis without its line "> Generated (UTC): ...".
    lines = regexp(text, '\n', 'split');
    keep = cellfun(@isempty, regexp(lines, '^> Generated \(UTC\):', 'once'));
    text = strjoin(lines(keep), sprintf('\n'));
end

function replayExample()
% Test: a replay of the example sends no request and gives the shipped overview.
    example = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'examples', 'chladni');
    topic = 'how sand and powder form Chladni figures on vibrating plates';
    folder = tempname();
    mkdir(folder);
    options = {'Model', 'claude-haiku-5-5', 'ApiKey', '', 'CacheFolder', fullfile(example, 'model_replies'), 'Verbose', false};
    screened = openAlexAnalyze(fullfile(example, 'chladni.jsonl'), 'Task', 'screen', 'Topic', topic, ...
        'Export', fullfile(folder, 'chladni.screen'), options{:});
    extracted = openAlexAnalyze(screened.file, 'Task', 'extract', 'Hint', 'plate material, plate size, frequency', ...
        'Export', fullfile(folder, 'chladni.screen.extract'), options{:});
    overview = openAlexAnalyze(extracted.file, 'Task', 'synthesize', 'Topic', topic, ...
        'Export', fullfile(folder, 'chladni.screen.extract.synthesize'), options{:});
    assert(screened.calls == 0 && extracted.calls == 0 && overview.calls == 0, 'a request was sent');
    scores = cellfun(@(record) record.llm.screen.score, screened.records);
    assert(numel(scores) == 142 && sum(scores >= 3) == 114, 'records and relevant records');
    assert(sum(cellfun(@(record) isfield(record.llm, 'extract'), extracted.records)) == 91, 'extracted records');
    shipped = fileread(fullfile(example, 'chladni.screen.extract.synthesize.md'));
    assert(strcmp(withoutTimeLine(overview.text), withoutTimeLine(shipped)), 'overview differs from the shipped one');
    % The numbers below are quoted in the text of the Live Script MATLAB/OpenAlexResearchAssistant.m.
    records = screened.records;
    origins = cellfun(@(record) record.origin, records, 'UniformOutput', false);
    names = {'search', 'search semantic', 'semantic'};
    assert(isequal(cellfun(@(name) sum(strcmp(origins, name)), names), [92 8 42]), 'records of each origin');
    years = cellfun(@(record) record.year, records);
    assert(min(years) == 1831 && max(years) == 2026 && sum(years >= 2000) == 96, 'publication years');
    assert(isequal(cellfun(@(name) sum(strcmp(origins, name) & scores >= 3), names), [68 8 38]), 'relevant records of each origin');
    citations = cellfun(@(record) record.citations, records);
    [~, order] = sortrows([-scores(:) -citations(:)]);
    assert(years(order(1)) == 1831 && citations(order(1)) == 1714, 'first record of the table');
    statedCount = 0;
    verifiedCount = 0;
    withStated = 0;
    for k = 1:numel(extracted.records)
        if ~isfield(extracted.records{k}.llm, 'extract')
            continue
        end
        list = extracted.records{k}.llm.extract.quantities;
        if isstruct(list)
            list = num2cell(reshape(list, 1, []));
        end
        isStated = cellfun(@(quantity) ~isempty(quantity.value), list);
        statedCount = statedCount + sum(isStated);
        verifiedCount = verifiedCount + sum(cellfun(@(quantity) isequal(quantity.quote_verified, true), list(isStated)));
        withStated = withStated + any(isStated);
    end
    assert(statedCount == 83 && verifiedCount == 82 && 91 - withStated == 53, 'quantities');
    text = overview.text;
    assert(numel(regexp(text, '\S+', 'match')) == 2698, 'words of the overview');
    assert(numel(regexp(text, '<a id="ref-\d+">', 'match')) == 39, 'references');
    listStart = strfind(text, '## References');
    assert(numel(regexp(text(listStart(1):end), '\S+', 'match')) == 1054, 'words of the reference list');
    assert(numel(regexp(text, '\(#ref-\d+\)', 'match')) == 88, 'citation links');
    assert(~isempty(strfind(text, 'Records: 142 read, 40 sent to the model')), 'records sent to the model'); %#ok<STREMP>
    assert(numel(dir(fullfile(example, 'model_replies', '*.txt'))) == 110, 'saved replies');
end
