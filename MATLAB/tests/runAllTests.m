%RUNALLTESTS  Run every MATLAB test and write the results to a file.
%
% The results go to MATLAB/tests/results/matlab_test_results.txt, with the
% MATLAB version. Run this script by its full path with run('...'), from any
% current folder.

% Find the tests folder and the code folder from the location of this file.
testsFolder = fileparts(mfilename('fullpath'));
codeFolder = fullfile(fileparts(testsFolder), 'code');
addpath(testsFolder, codeFolder);

% Run each test file and collect the results.
testFiles = dir(fullfile(testsFolder, 'test*.m'));
allResults = struct('name', {}, 'passed', {}, 'message', {});
for k = 1:numel(testFiles)
    [~, testName] = fileparts(testFiles(k).name);
    fprintf('Step %d of %d. Run %s.\n', k, numel(testFiles), testName);
    allResults = [allResults feval(testName)]; %#ok<AGROW>
end

% Write the version, the counts and one line per test to the results file.
resultsFolder = fullfile(testsFolder, 'results');
if ~exist(resultsFolder, 'dir'), mkdir(resultsFolder); end
fid = fopen(fullfile(resultsFolder, 'matlab_test_results.txt'), 'w');
fprintf(fid, 'OpenAlexResearchAssistant MATLAB test results\n');
fprintf(fid, 'Date: %s\n', datestr(now, 'yyyy-mm-dd HH:MM'));
fprintf(fid, 'Version: %s\n', version);
fprintf(fid, 'Tests run: %d\n', numel(allResults));
fprintf(fid, 'Failures: %d\n\n', sum(~[allResults.passed]));
for k = 1:numel(allResults)
    if allResults(k).passed, status = 'ok'; else, status = 'FAIL'; end
    fprintf(fid, '%s ... %s %s\n', allResults(k).name, status, allResults(k).message);
end
fclose(fid);
fprintf('Tests run: %d, failures: %d\n', numel(allResults), sum(~[allResults.passed]));
