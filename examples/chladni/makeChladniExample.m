%MAKECHLADNIEXAMPLE  Make the files of the Chladni example with live requests.
%
% Purpose: Search OpenAlex for works on Chladni plates by keywords and by
%     meaning, screen the merged records for a topic, extract the content of
%     the relevant abstracts, and write a cited overview as Markdown and
%     HTML. The files and the model replies
%     are written into the folder of this script. With these files, the Live
%     Script of the package runs without a network connection and without an
%     API key, because every model reply is read from the folder model_replies.
% Requirements: a network connection, and a key for the model provider in
%     the environment variable ANTHROPIC_API_KEY or in the keys folder
%     beside the project folder (see README.md).
% Outputs: in this folder, chladni.jsonl and the five other export files,
%     chladni.screen.jsonl, chladni.screen.extract.jsonl,
%     chladni.screen.extract.synthesize.md and .html, the folder model_replies, and
%     example_log.txt with the progress lines.
% Run time: a few minutes. The number of model requests is printed at the
%     end of each task.

% Find this folder and add the code folder of the package to the path.
here = fileparts(mfilename('fullpath'));
addpath(fullfile(fileparts(fileparts(here)), 'MATLAB', 'code'));
% Set the search text, the topic of the screening, the hint for extraction, and the model.
searchText = 'Chladni plate';
topic = 'how sand and powder form Chladni figures on vibrating plates';
hint = 'plate material, plate size, frequency';
model = 'claude-haiku-5-5';
cacheFolder = fullfile(here, 'model_replies');
% Remove the model replies of an earlier run, so that the folder holds the replies of this run alone.
if exist(cacheFolder, 'dir') == 7
    rmdir(cacheFolder, 's');
end
% Keep the progress lines in a log file.
logFile = fullfile(here, 'example_log.txt');
if exist(logFile, 'file') == 2
    delete(logFile);
end
diary(logFile);
fprintf('Step 1 of 4. Search OpenAlex for "%s".\n', searchText);
% Search the titles, abstracts and keywords for the search text, most cited first, and add the works
% that are closest in meaning to the topic. Write the six export files.
found = openAlexSearch(searchText, 'Mode', 'both', 'SemanticQuery', topic, 'Export', fullfile(here, 'chladni'));
fprintf('Step 2 of 4. Screen %d records.\n', numel(found.records));
% Score each record from 0 to 5 for relevance to the topic.
screened = openAlexAnalyze(fullfile(here, 'chladni.jsonl'), 'Task', 'screen', 'Topic', topic, ...
    'Model', model, 'CacheFolder', cacheFolder);
fprintf('Step 3 of 4. Extract the content of the relevant abstracts.\n');
% Extract the content of each abstract whose record has a score of at least extract.minScore.
extracted = openAlexAnalyze(screened.file, 'Task', 'extract', 'Hint', hint, ...
    'Model', model, 'CacheFolder', cacheFolder);
fprintf('Step 4 of 4. Write the overview.\n');
% Write the cited overview as Markdown and as an HTML page.
overview = openAlexAnalyze(extracted.file, 'Task', 'synthesize', 'Topic', topic, ...
    'Model', model, 'CacheFolder', cacheFolder);
fprintf('Done. Open %s in a browser.\n', overview.html);
diary off
% Remove the location of the project folder from the log, so that the log names files relative to that folder.
projectFolder = fileparts(fileparts(here));
logText = strrep(fileread(logFile), [projectFolder filesep], '');
fid = fopen(logFile, 'w');
fwrite(fid, logText);
fclose(fid);
