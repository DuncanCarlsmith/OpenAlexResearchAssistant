function results = testParameters()
%TESTPARAMETERS  Tests of the shared parameter table and its access functions.
%
% Kind: verification. The tests compare the code with Section 4 of the design
% proposal and with shared/parameters.csv. No test here is anchored outside
% the package. The Python file tests/test_parameters.py has the same tests.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    results = struct('name', {}, 'passed', {}, 'message', {});
    results(end+1) = runOne('table has eight columns and unique paths', @tableColumns);
    results(end+1) = runOne('defaults have the table values', @defaultValues);
    results(end+1) = runOne('defaults are valid', @defaultsValid);
    results(end+1) = runOne('value outside range is rejected', @outsideRange);
    results(end+1) = runOne('text in place of number is rejected', @textForNumber);
    results(end+1) = runOne('unknown option is rejected', @unknownOption);
    results(end+1) = runOne('unknown and missing parameters are rejected', @unknownAndMissing);
    results(end+1) = runOne('defaults agree with the shared reference', @sharedReference);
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

function expectError(P, message)
% Check that validateParameters stops with exactly the given message.
    try
        validateParameters(P);
    catch err
        assert(strcmp(err.message, message), ['wrong message: ' err.message]);
        return
    end
    error('validateParameters accepted an invalid parameter.');
end

function tableColumns()
% Test: table has eight columns and unique paths.
    rows = parameterTable();
    columns = {'path'; 'default'; 'unit'; 'rule'; 'class'; 'source'; 'tryThis'; 'description'};
    assert(isequal(fieldnames(rows), columns), 'column names');
    assert(numel(unique({rows.path})) == numel(rows), 'paths are not unique');
end

function defaultValues()
% Test: defaults have the table values.
    P = defaultParameters();
    assert(P.search.maxResults == 100, 'search.maxResults');
    assert(P.search.pagePause == 0.15, 'search.pagePause');
    assert(isempty(P.search.fromYear), 'search.fromYear');
    assert(isequal(P.llm.retryStatus, [429 500 502 503 529]), 'llm.retryStatus');
    assert(strcmp(P.llm.provider, 'anthropic'), 'llm.provider');
    assert(strcmp(P.meta.search.timeout.unit, 's'), 'unit of search.timeout');
end

function defaultsValid()
% Test: defaults are valid.
    P = defaultParameters();
    assert(isequal(validateParameters(P), P), 'P changed');
end

function outsideRange()
% Test: value outside range is rejected.
    P = defaultParameters();
    P.search.pagePause = 99;
    expectError(P, 'Parameter search.pagePause = 99 s is outside the valid range 0 to 10.');
end

function textForNumber()
% Test: text in place of number is rejected.
    P = defaultParameters();
    P.llm.maxTokens = 'many';
    expectError(P, 'Parameter llm.maxTokens must be a number in tokens.');
end

function unknownOption()
% Test: unknown option is rejected.
    P = defaultParameters();
    P.llm.provider = 'other';
    expectError(P, 'Parameter llm.provider = other is not one of: anthropic, openai.');
end

function unknownAndMissing()
% Test: unknown and missing parameters are rejected.
    P = defaultParameters();
    P.search.notInTable = 1;
    expectError(P, 'Parameter search.notInTable is not in the parameter table.');
    P = defaultParameters();
    P.llm = rmfield(P.llm, 'timeout');
    expectError(P, 'Parameter llm.timeout is missing.');
end

function sharedReference()
    % Build one line "path=value" per parameter, in table order.
    P = defaultParameters();
    rows = parameterTable();
    dump = '';
    for k = 1:numel(rows)
        parts = strsplit(rows(k).path, '.');
        value = P.(parts{1}).(parts{2});
        if ischar(value)
            text = value;
        else
            text = strtrim(sprintf('%g ', value));
        end
        dump = [dump rows(k).path '=' text sprintf('\n')]; %#ok<AGROW>
    end
    % Compare with the file that the Python test also uses.
    here = fileparts(mfilename('fullpath'));
    projectFolder = fileparts(fileparts(here));
    reference = fileread(fullfile(projectFolder, 'verification', 'parameter_defaults_reference.txt'));
    assert(strcmp(dump, reference), 'MATLAB defaults differ from the shared reference');
end
