function results = testKeys()
%TESTKEYS  Tests of openAlexKeyStatus, the report of the available API keys.
%
% Kind: verification. The tests set and remove an environment variable with
% a name that no service uses, so no key of the user is read or changed.
% The Python file tests/test_keys.py has the same tests.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    tests = {'keys: a key in the environment is found and is not returned', @foundInEnvironment; ...
        'keys: an absent key is reported as not found', @absentKey; ...
        'keys: the default names are the three of the package', @defaultNames; ...
        'keys: a name and curly quotes around a key are removed', @cleanedKey; ...
        'keys: a key with a wrong character is refused and not shown', @refusedKey; ...
        'keys: the model list has the model of the example', @modelList; ...
        'keys: the example settings agree with the example files', @exampleSettings};
    results = struct('name', {}, 'passed', {}, 'message', {});
    for k = 1:size(tests, 1)
        results(k) = struct('name', tests{k, 1}, 'passed', true, 'message', '');
        try
            tests{k, 2}();
        catch err
            results(k).passed = false;
            results(k).message = err.message;
        end
    end
end

function foundInEnvironment()
% Test: a key in the environment is found and is not returned.
    name = 'OPENALEX_RESEARCH_ASSISTANT_TEST_KEY';
    secret = 'test-value-not-a-key';
    setenv(name, secret);
    status = openAlexKeyStatus({name});
    setenv(name, '');
    assert(status.found, 'key not found');
    assert(strcmp(status.source, 'environment variable'), 'wrong source');
    assert(isequal(sort(fieldnames(status))', {'found', 'name', 'source'}), 'unexpected fields');
    assert(isempty(strfind([status.name status.source], secret)), 'the key is in the result'); %#ok<STREMP>
end

function absentKey()
% Test: an absent key is reported as not found.
    name = 'OPENALEX_RESEARCH_ASSISTANT_TEST_KEY_ABSENT';
    setenv(name, '');
    status = openAlexKeyStatus({name});
    assert(~status.found, 'key reported as found');
    assert(strcmp(status.source, 'not found'), 'wrong source');
end

function defaultNames()
% Test: the default names are the three of the package.
    status = openAlexKeyStatus();
    assert(isequal({status.name}, {'OPENALEX_API_KEY', 'ANTHROPIC_API_KEY', 'OPENAI_API_KEY'}), 'wrong names');
    assert(all(ismember({status.source}, {'environment variable', 'key file', 'not found'})), 'wrong source text');
end

function settings = readSettings()
% Return the settings of the Chladni example from its file settings.json.
    example = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'examples', 'chladni');
    settings = jsondecode(fileread(fullfile(example, 'settings.json')));
    settings.folder = example;
end

function modelList()
% Test: the model list has the model of the example.
    models = openAlexModels();
    assert(isequal(sort(fieldnames(models))', {'model', 'note', 'provider'}), 'unexpected fields');
    assert(all(ismember({models.provider}, {'anthropic', 'openai'})), 'unknown provider');
    assert(~any(cellfun(@isempty, {models.model})), 'empty model name');
    settings = readSettings();
    assert(any(strcmp({models.provider}, settings.provider) & strcmp({models.model}, settings.model)), 'model of the example not listed');
end

function exampleSettings()
% Test: the example settings agree with the example files.
    settings = readSettings();
    manifest = jsondecode(fileread(fullfile(settings.folder, 'chladni.manifest.json')));
    assert(strcmp(settings.searchText, manifest.search.query), 'search text');
    assert(strcmp(settings.topic, manifest.search.semantic_query), 'topic');
    overview = fileread(fullfile(settings.folder, 'chladni.screen.extract.synthesize.md'));
    assert(~isempty(strfind(overview, sprintf('> Model: %s %s', settings.provider, settings.model))), 'model'); %#ok<STREMP>
    assert(~isempty(strfind(overview, ['> Topic: ' settings.topic])), 'topic of the overview'); %#ok<STREMP>
end

function cleanedKey()
% Test: a name and curly quotes around a key are removed.
    name = 'OPENALEX_RESEARCH_ASSISTANT_TEST_KEY';
    left = native2unicode([226 128 156], 'UTF-8');
    right = native2unicode([226 128 157], 'UTF-8');
    stored = {'test-value_1', '"test-value_1"', ['anthropic_key=' left 'test-value_1' right], 'export NAME = ''test-value_1''  '};
    for k = 1:numel(stored)
        setenv(name, stored{k});
        status = openAlexKeyStatus({name});
        setenv(name, '');
        assert(status.found && strcmp(status.source, 'environment variable'), sprintf('form %d not accepted', k));
    end
end

function refusedKey()
% Test: a key with a wrong character is refused and not shown.
    name = 'OPENALEX_RESEARCH_ASSISTANT_TEST_KEY';
    setenv(name, 'test value secret');
    status = openAlexKeyStatus({name});
    setenv(name, '');
    assert(~status.found, 'key reported as usable');
    assert(strcmp(status.source, 'environment variable, not usable'), 'wrong source');
    assert(isempty(strfind([status.name status.source], 'secret')), 'the key is in the result'); %#ok<STREMP>
end
