function out = openAlexAnalyze(records, varargin)
%OPENALEXANALYZE  Digest a set of records with an AI model.
%
% Purpose: Screen records for relevance to a topic, extract structured
%     content from abstracts, or write a cited overview, with checks that tie
%     the output of the model to the records. Defined in Sections 3 and 6 of
%     the design proposal. The Python function openAlexAnalyze has the same
%     steps, sends the same prompts, and has the same error messages. A
%     synthesis written by the two languages from the same model reply is
%     identical apart from its time line.
% Inputs: records, the path of a .jsonl file written by openAlexSearch or by
%     this function (char), the struct returned by openAlexSearch, a struct
%     array of records, or a cell array of record structs.
%     Name-value options:
%     'Task' (char), one of screen, extract and synthesize, default screen;
%     'Topic' (char), needed for screen and synthesize; 'Hint' (char), for
%     extract, quantities of particular interest; 'Provider' (char),
%     anthropic or openai, by default llm.provider; 'Model' (char), by
%     default llm.model, then the environment variable
%     OPENALEX_RESEARCH_ASSISTANT_MODEL; 'ApiKey' (char), by default found
%     by findKey under ANTHROPIC_API_KEY or OPENAI_API_KEY; 'BaseUrl' (char),
%     by default the address of the provider in the parameter table;
%     'MinScore' (double), the lowest screening score used, by default
%     extract.minScore for extract and synthesize.minScore for synthesize;
%     'Limit' (double), the number of records used, from the start, by
%     default every record; 'CacheFolder' (char), default 'auto' for the
%     folder cache.folderName beside the input file, '' for no cache; 'Export' (char), the base path of
%     the output file, by default the input path without .jsonl, followed by
%     the task; 'Parameters', a parameter struct, by default
%     defaultParameters(); 'Transport', a function handle [status, text] =
%     f(address, headerNames, headerValues, body, timeout) used in tests,
%     where the Python function passes the headers as one dict and so has
%     four inputs; 'Sleep', a function handle of a time in s, default
%     @pause; 'Verbose' (logical), default true.
% Outputs: out, a struct with records (cell array of structs), calls
%     (double, the number of requests sent), file (char, the output file, or
%     ''), html (char, for synthesize the HTML page written beside the
%     Markdown file by openAlexReport, otherwise ''), cutOff (logical), and
%     for synthesize text (char) and unknown (cell array of char).
% Equations: see the local functions runScreen, runExtract, runSynthesize
%     and linkCitations.
% Simplifications: the model sees titles and abstracts, not full texts. A
%     reply that was cut off is not kept in the cache. A JSON null in an
%     extraction is written back as an empty array.
% Random draw order: no random numbers are used.
% Input checks: error OpenAlexResearchAssistant:analyze with one of these
%     messages.
%     "Task must be one of: screen, extract, synthesize."
%     "Give a topic with at least <n> letters or digits for the task "<task>"."
%     "No records to analyze."
%     "No model set. Pass a model name, or set the environment variable
%     OPENALEX_RESEARCH_ASSISTANT_MODEL."
%     "No API key for the provider "<provider>". Set the environment
%     variable <name>." This error is raised only where a request must be
%     sent. Replies in the cache need no key.
%     "Model request failed (HTTP <status>): <text>"
%     "The reply of the model API was not in the expected form."
%     "The model returned no text."
%     "The model reply contained no valid JSON." with advice where the reply
%     was cut off.
%     "The extraction reply was not a JSON object."
%     "No record has a screening score of at least <limit>."
%     "Provider must be one of: anthropic, openai."
%     The parameter messages of validateParameters also apply, and the
%     error OpenAlexResearchAssistant:key of findKey for a stored key that
%     is not usable. An error of the default transport (no network,
%     timeout) is passed on unchanged.
% Covering tests: tests/testAnalyze.m.

    % Read the options.
    parser = inputParser;
    parser.FunctionName = 'openAlexAnalyze';
    textNames = {'Topic', 'Hint', 'Provider', 'Model', 'ApiKey', 'BaseUrl', 'Export'};
    % Add the text options, whose default is empty.
    for k = 1:numel(textNames)
        parser.addParameter(textNames{k}, '');
    end
    emptyNames = {'MinScore', 'Limit', 'Parameters', 'Transport'};
    % Add the options whose default is no value.
    for k = 1:numel(emptyNames)
        parser.addParameter(emptyNames{k}, []);
    end
    parser.addParameter('Task', 'screen');
    % Give the cache folder its default, the folder beside the input file.
    parser.addParameter('CacheFolder', 'auto');
    % Wait with pause and print progress unless the caller chooses otherwise.
    parser.addParameter('Sleep', @pause);
    parser.addParameter('Verbose', true);
    parser.parse(varargin{:});
    % Take the parsed options.
    o = parser.Results;
    % Start from the parameter table and check it.
    P = o.Parameters;
    if isempty(P)
        P = defaultParameters();
    end
    % Check every parameter against its rule.
    validateParameters(P);
    % Reject an unknown task.
    task = o.Task;
    if ~any(strcmp(task, {'screen', 'extract', 'synthesize'}))
        fail('Task must be one of: screen, extract, synthesize.');
    end
    % Reject a topic with too few letters and digits, such as a row of dots.
    needed = P.analyze.minTopicCharacters;   % characters
    if ~strcmp(task, 'extract') && sum(isstrprop(o.Topic, 'alphanum')) < needed
        fail('Give a topic with at least %d letters or digits for the task "%s".', needed, task);
    end
    % Read the records from a file, a cell array, a struct array or the output of a search.
    base = '';
    source = 'records in memory';
    if ischar(records)
        % Decode one record per line that is not empty.
        base = regexprep(records, '\.jsonl$', '');
        [~, name, ending] = fileparts(records);
        source = [name ending];
        % Split the file into lines.
        lines = regexp(fileread(records), '\r?\n', 'split');
        lines = lines(~cellfun(@isempty, strtrim(lines)));
        % Decode each line into a record.
        records = cellfun(@jsondecode, lines, 'UniformOutput', false);
    elseif isstruct(records) && isfield(records, 'records')
        % Take the records of a search output.
        records = num2cell(records.records(:))';
    elseif isstruct(records)
        records = num2cell(records(:))';
    end
    % Use the first records where a limit was given.
    if ~isempty(o.Limit)
        records = records(1:min(end, o.Limit));
    end
    % Stop where no record is left.
    if isempty(records)
        fail('No records to analyze.');
    end
    % Choose the provider and the model.
    provider = o.Provider;
    if isempty(provider)
        provider = P.llm.provider;
    end
    % Stop where the provider is not one of the two known forms of API.
    if ~any(strcmp(provider, {'anthropic', 'openai'}))
        fail('Provider must be one of: anthropic, openai.');
    end
    % Take the model from the option, the table or the environment.
    model = firstNonEmpty({o.Model, P.llm.model, getenv('OPENALEX_RESEARCH_ASSISTANT_MODEL')});
    % Stop where no model name was found.
    if isempty(model)
        fail(['No model set. Pass a model name, or set the environment variable ' ...
            'OPENALEX_RESEARCH_ASSISTANT_MODEL.']);
    end
    % Find the key of the provider.
    keyNames = struct('anthropic', 'ANTHROPIC_API_KEY', 'openai', 'OPENAI_API_KEY');
    key = o.ApiKey;
    if any(strcmp('ApiKey', parser.UsingDefaults))
        % Look for the key in the environment and in the keys folder.
        key = findKey(keyNames.(provider));
    end
    % Leave a missing key until a request must be sent, so that cached replies need no key.
    keyNeeded = isempty(key) && isempty(o.Transport);
    % Choose the cache folder beside the input file unless the caller chose one.
    cacheFolder = o.CacheFolder;
    if strcmp(cacheFolder, 'auto')
        cacheFolder = '';
        % Put the cache folder beside the input file.
        if ~isempty(base)
            cacheFolder = fullfile(fileparts(base), P.cache.folderName);
        end
    end
    % Collect what every model request needs.
    context = struct('P', P, 'provider', provider, 'model', model, 'key', key, 'sleep', o.Sleep, ...
        'cacheFolder', cacheFolder, 'verbose', logical(o.Verbose), 'system', promptText('system', {}));
    % Take the base address of the provider from the parameter table.
    tableBase = P.llm.anthropicBaseUrl;
    if strcmp(provider, 'openai')
        tableBase = P.llm.openaiBaseUrl;
    end
    % Use the address of the caller where one was given, without a final slash.
    context.base = regexprep(firstNonEmpty({o.BaseUrl, tableBase}), '/+$', '');
    context.counter = containers.Map({'calls'}, {0});
    % Keep whether a key is missing, and the name of its environment variable.
    context.keyNeeded = keyNeeded;
    context.keyName = keyNames.(provider);
    % Use the token limit of the synthesis for its one long reply.
    context.maxTokens = P.llm.maxTokens;
    if strcmp(task, 'synthesize')
        context.maxTokens = P.synthesize.maxTokens;
    end
    % Use the transport of the caller, or the HTTP interface of MATLAB by default.
    context.transport = o.Transport;
    if isempty(context.transport)
        context.transport = @defaultTransport;
    end
    % Choose the base path of the output file.
    out = struct('file', '', 'html', '', 'cutOff', false);
    if ~isempty(o.Export)
        base = o.Export;
    % Add the task to the base path of the input file.
    elseif ~isempty(base)
        base = [base '.' task];
    end
    if strcmp(task, 'synthesize')
        % Run the synthesis and write the overview.
        [out.text, out.unknown, out.cutOff] = runSynthesize(context, records, o.Topic, o.MinScore, source);
        if ~isempty(base)
            % Write the overview in UTF-8.
            out.file = [base '.md'];
            writeTextFile(out.file, out.text, []);
            % Write the overview as an HTML page with links, beside the Markdown file.
            report = openAlexReport(out.file, 'Parameters', P, 'Verbose', false);
            out.html = report.html;
            logLine(context, 'Wrote %s', out.html);
        end
        % Warn about cited IDs that are not records.
        if ~isempty(out.unknown)
            logLine(context, 'WARNING: the model cited ids not in the record set: %s', strjoin(out.unknown, ', '));
        end
    else
        % Run the task.
        if strcmp(task, 'screen')
            [records, out.cutOff] = runScreen(context, records, o.Topic);
        else
            [records, out.cutOff] = runExtract(context, records, o.Hint, o.MinScore);
        end
        % Write the records where a base path exists.
        if ~isempty(base)
            % Write one JSON record per line.
            out.file = [base '.jsonl'];
            lines = cellfun(@(r) [jsonencode(r) sprintf('\n')], records, 'UniformOutput', false);
            writeTextFile(out.file, [lines{:}], []);
        end
    end
    % Warn about a reply that stopped at the token limit.
    if out.cutOff
        logLine(context, 'WARNING: a model reply was cut off at the token limit of %d tokens.', context.maxTokens);
    end
    % Report the output file and the number of requests.
    out.records = records;
    out.calls = context.counter('calls');
    logLine(context, 'Wrote %s (%d model requests)', firstNonEmpty({out.file, 'no file'}), out.calls);
end

function fail(varargin)
%FAIL  Stop with the error identifier of the analysis and a message.
%
% Inputs: a format and its arguments, as for sprintf.
% Outputs: none.
% Equations: none.

    error('OpenAlexResearchAssistant:analyze', '%s', sprintf(varargin{:}));
end

function logLine(context, varargin)
%LOGLINE  Print one progress line when the analysis is verbose.
%
% Inputs: context (struct) with the field verbose; a format and its
%     arguments, as for sprintf.
% Outputs: none.
% Equations: none.

    if context.verbose
        fprintf('%s\n', sprintf(varargin{:}));
    end
end

function value = firstNonEmpty(candidates)
%FIRSTNONEMPTY  Return the first text of a list that is not empty.
%
% Inputs: candidates, a cell array of char.
% Outputs: value (char), '' where every candidate is empty.
% Equations: none.

    value = '';
    filled = find(~cellfun(@isempty, candidates), 1);
    if ~isempty(filled)
        % Return the first filled candidate.
        value = candidates{filled};
    end
end

function value = getPath(value, varargin)
%GETPATH  Follow a chain of field names through nested structs.
%
% Inputs: value, a decoded JSON value; then the field names in order.
% Outputs: value at the end of the chain, or [] where a step is missing.
% Equations: none.

    for k = 1:numel(varargin)
        % Stop at a value that is not a scalar struct with the field.
        if ~(isstruct(value) && isscalar(value) && isfield(value, varargin{k}))
            value = [];
            return
        end
        value = value.(varargin{k});
    end
end

function text = textOf(value)
%TEXTOF  Return a value if it is text, and an empty text otherwise.
%
% Inputs: value, any decoded JSON value.
% Outputs: text (char row, '' for no text).
% Equations: none.

    text = '';
    if ischar(value) && ~isempty(value)
        text = value(:)';
    end
end

function list = asCell(value)
%ASCELL  Return a decoded JSON array as a row cell array.
%
% Inputs: value, [] or a cell array, a struct array or a char.
% Outputs: list, a 1-by-N cell array with one element per array element.
% Equations: none.

    if isempty(value)
        list = cell(1, 0);
    elseif iscell(value)
        % Return a cell array as a row.
        list = value(:)';
    elseif ischar(value)
        list = {value};
    else
        % Return each element of an array in its own cell.
        list = num2cell(value(:))';
    end
end

function [status, reply] = defaultTransport(address, headerNames, headerValues, body, timeout)
%DEFAULTTRANSPORT  Post one request to a model API with matlab.net.http.
%
% Inputs: address (char); headerNames and headerValues (cell arrays of
%     char); body (struct), sent as JSON; timeout (double), the longest wait
%     in s.
% Outputs: status (double), the HTTP status; reply (char), the body as JSON
%     text.
% Equations: none.

    % Build the header fields of the request.
    fields = matlab.net.http.HeaderField(headerNames{1}, headerValues{1});
    for k = 2:numel(headerNames)
        fields(k) = matlab.net.http.HeaderField(headerNames{k}, headerValues{k});
    end
    % Send the body, which MATLAB encodes as JSON.
    request = matlab.net.http.RequestMessage('POST', fields, matlab.net.http.MessageBody(body));
    options = matlab.net.http.HTTPOptions('ConnectTimeout', timeout);
    response = send(request, matlab.net.URI(address), options);
    % Read the HTTP status of the reply.
    status = double(response.StatusCode);
    % Return the reply as JSON text, whatever form MATLAB decoded it into.
    data = response.Body.Data;
    if isstruct(data) || iscell(data)
        reply = jsonencode(data);
    % Decode a reply that arrived as bytes.
    elseif isnumeric(data)
        reply = native2unicode(uint8(data(:)'), 'UTF-8');
    else
        reply = char(data);
    end
end

function text = promptText(name, values)
%PROMPTTEXT  Read a prompt file and fill in its placeholders.
%
% Inputs: name (char), the file name in shared/prompts without .txt; values,
%     an N-by-2 cell array of placeholder names and texts.
% Outputs: text (char), the prompt without white space at its end.
% Equations: none.

    text = fileread(fullfile(sharedFolder(), 'prompts', [name '.txt']));
    for k = 1:size(values, 1)
        text = strrep(text, ['{{' values{k, 1} '}}'], values{k, 2});
    end
    % Remove white space at the end.
    text = regexprep(text, '\s+$', '');
end

function [text, cutOff] = complete(context, system, user)
%COMPLETE  Send one prompt to the model and return its reply.
%
% Inputs: context (struct) with P, provider, model, key, keyNeeded, keyName,
%     base, maxTokens, transport, sleep, cacheFolder and counter; system and user
%     (char), the prompts.
% Outputs: text (char), the reply; cutOff (logical), true where the model
%     stopped at the token limit. A reply that was not cut off is kept in
%     the cache folder and returned from there at the next call. A reply
%     from the cache needs no API key.
% Equations: the cache file name is the SHA-256 digest, in hexadecimal, of
%     provider|~|model|~|maxTokens|~|system|~|user in UTF-8, with the ending
%     .txt. The wait before attempt k + 1 is retryBase^k s.

    P = context.P;
    maxTokens = context.maxTokens;
    cutOff = false;
    % Return a reply that the cache folder already holds.
    name = strjoin({context.provider, context.model, sprintf('%d', maxTokens), system, user}, '|~|');
    cachePath = '';
    if ~isempty(context.cacheFolder)
        % Name the cache file by the SHA-256 digest of the request.
        cachePath = fullfile(context.cacheFolder, [sha256Hex(name) '.txt']);
        if exist(cachePath, 'file')
            text = fileread(cachePath);
            return
        end
    end
    % Stop where a request must be sent and no key was found.
    if context.keyNeeded
        fail('No API key for the provider "%s". Set the environment variable %s.', context.provider, context.keyName);
    end
    % Build the address, the headers and the body for the provider.
    if strcmp(context.provider, 'anthropic')
        address = [context.base '/v1/messages'];
        headerNames = {'x-api-key', 'anthropic-version', 'Content-Type'};
        % List the values of the three headers.
        headerValues = {context.key, P.llm.anthropicVersion, 'application/json'};
        % Write the Anthropic body, with the system prompt in its own field.
        body = struct('model', context.model, 'max_tokens', maxTokens, 'system', system, ...
            'messages', {{struct('role', 'user', 'content', user)}});
    else
        % Write the body for an OpenAI-compatible API, with the system prompt as a message.
        address = [context.base '/chat/completions'];
        headerNames = {'Authorization', 'Content-Type'};
        headerValues = {['Bearer ' context.key], 'application/json'};
        % List the model, the token limit and the two messages.
        body = struct('model', context.model, 'max_tokens', maxTokens, 'messages', ...
            {{struct('role', 'system', 'content', system), struct('role', 'user', 'content', user)}});
    end
    % Send the request up to llm.retryCount times.
    for attempt = 1:P.llm.retryCount
        timeout = P.llm.timeout;   % s
        [status, reply] = context.transport(address, headerNames, headerValues, body, timeout);
        % Stop at a success or a final status.
        final = status == P.llm.successStatus || ~any(status == P.llm.retryStatus);
        if final || attempt == P.llm.retryCount
            break
        end
        % Wait before the next attempt.
        wait = P.llm.retryBase ^ attempt;   % s
        context.sleep(wait);
    end
    context.counter('calls') = context.counter('calls') + 1;
    % Report a failed request without the key.
    if status ~= P.llm.successStatus
        if ~isempty(context.key)
            reply = strrep(reply, context.key, '[key removed]');
        end
        % Stop with the status and the start of the reply.
        fail('Model request failed (HTTP %d): %s', status, reply(1:min(end, P.llm.errorChars)));
    end
    % Read the text and the stop reason from the reply of the provider.
    try
        data = jsondecode(reply);
        if strcmp(context.provider, 'anthropic')
            % Join the text parts of an Anthropic reply.
            parts = asCell(data.content);
            isText = cellfun(@(p) ~isfield(p, 'type') || strcmp(p.type, 'text'), parts);
            texts = cellfun(@(p) textOf(getPath(p, 'text')), parts(isText), 'UniformOutput', false);
            % Join the texts and read the stop reason.
            text = [texts{:}];
            cutOff = strcmp(textOf(getPath(data, 'stop_reason')), 'max_tokens');
        else
            % Take the first choice of an OpenAI-compatible reply.
            choices = asCell(data.choices);
            text = textOf(choices{1}.message.content);
            cutOff = strcmp(textOf(getPath(choices{1}, 'finish_reason')), 'length');
        end
    catch
        % Report a reply with an unexpected structure.
        fail('The reply of the model API was not in the expected form.');
    end
    % Stop where the reply has no text.
    if isempty(text)
        fail('The model returned no text.');
    end
    % Keep a complete reply in the cache folder.
    if ~isempty(cachePath) && ~cutOff
        if ~exist(context.cacheFolder, 'dir')
            mkdir(context.cacheFolder);
        end
        % Write the reply to the cache file.
        writeTextFile(cachePath, text, []);
    end
end

function value = parseJson(context, text, cutOff)
%PARSEJSON  Return the first JSON array or object in a model reply.
%
% Inputs: context (struct) with P; text (char), the reply; cutOff
%     (logical), true where the reply stopped at the token limit.
% Outputs: value, the decoded array or object.
% Equations: none.

    % Remove the code fences that a model may put around JSON.
    stripped = regexprep(text, '```(?:json)?', '');
    starts = find(stripped == '[' | stripped == '{');
    for first = starts
        % Choose the closing bracket that belongs to the opening bracket.
        closer = ']';
        if stripped(first) == '{'
            closer = '}';
        end
        % Try each closing bracket, the last one first, and return the first success.
        ends = first - 1 + find(stripped(first:end) == closer);
        for last = fliplr(ends)
            try
                value = jsondecode(stripped(first:last));
                return
            catch
            end
        end
    end
    % Report a reply without JSON, with advice where it was cut off.
    message = 'The model reply contained no valid JSON.';
    if cutOff
        message = sprintf(['%s The reply was cut off at the token limit of %d tokens. Raise llm.maxTokens ' ...
            'or lower screen.batchSize.'], message, context.maxTokens);
    end
    % Stop with the message.
    fail('%s', message);
end

function tf = hasAbstract(record)
%HASABSTRACT  Return true where a record has a usable abstract.
%
% Inputs: record (struct).
% Outputs: tf (logical).
% Equations: none.

    flag = getPath(record, 'has_abstract');
    tf = islogical(flag) && isscalar(flag) && flag && ~isempty(textOf(getPath(record, 'abstract')));
end

function text = abstractFor(record, limit)
%ABSTRACTFOR  Return the abstract text that is sent to the model.
%
% Inputs: record (struct); limit (double), the largest number of characters.
% Outputs: text (char), the abstract, or a notice for a record without an
%     abstract. An abstract longer than the limit is cut at the last space
%     within the limit, or at the limit where it has no space, and gets
%     the mark ' [abstract cut by the program at <limit> characters]'.
% Equations: the limit counts characters. In Octave, where a char array holds
%     UTF-8 bytes, the characters are found with a regular expression.

    if ~hasAbstract(record)
        text = '[NO ABSTRACT AVAILABLE]';
        return
    end
    % Shorten an abstract that is longer than the limit.
    text = record.abstract;
    % Find the end of each character, which is one element in MATLAB and one to four bytes in Octave.
    ends = regexp(text, '[\s\S]', 'end');
    if numel(ends) > limit
        % Take the limit of characters and the character that follows them.
        following = text(ends(limit) + 1);
        kept = text(1:ends(limit));
        % Keep whole words where the cut would fall inside a word.
        spaces = find(kept == ' ');
        if following ~= ' ' && ~isempty(spaces)
            kept = kept(1:spaces(end) - 1);
        end
        % Remove spaces at the end and add the mark.
        kept = regexprep(kept, ' +$', '');
        text = sprintf('%s [abstract cut by the program at %d characters]', kept, limit);
    end
end

function text = yearText(record)
%YEARTEXT  Return the year of a record as text.
%
% Inputs: record (struct).
% Outputs: text (char), the year, or n.d. for a record without a year.
% Equations: none.

    text = 'n.d.';
    if record.year > 0
        text = sprintf('%d', record.year);
    end
end

function score = scoreOf(record)
%SCOREOF  Return the screening score of a record, or zero.
%
% Inputs: record (struct).
% Outputs: score (double); zero for a record without a valid score.
% Equations: none.

    score = getPath(record, 'llm', 'screen', 'score');
    if ~(isnumeric(score) && isscalar(score) && ~isnan(score))
        score = 0;
    end
end

function text = normalizeText(text)
%NORMALIZETEXT  Return a text in lower case with single spaces.
%
% Inputs: text (char).
% Outputs: text (char).
% Equations: none.

    text = strtrim(regexprep(lower(text), '\s+', ' '));
end

function [records, anyCutOff] = runScreen(context, records, topic)
%RUNSCREEN  Score each record for relevance to a topic.
%
% Inputs: context (struct); records (cell array of structs); topic (char).
% Outputs: records, each with llm.screen, a struct with topic, score, reason
%     and basis; anyCutOff (logical), true where a reply was cut off.
% Equations: a score s is kept where screen.scoreMin <= s <= screen.scoreMax.
%     A score that is not kept is NaN, which is written to JSON as null.

    P = context.P;
    batch = P.screen.batchSize;   % records
    anyCutOff = false;
    % Screen the records in groups of screen.batchSize.
    for start = 1:batch:numel(records)
        group = start:min(start + batch - 1, numel(records));
        % Describe each record of the group by ID, title, year, venue and abstract.
        limit = P.screen.abstractChars;   % characters
        blocks = cellfun(@(r) sprintf('id: %s\ntitle: %s\nyear: %s\nvenue: %s\nabstract: %s', r.id, r.title, ...
            yearText(r), r.venue, abstractFor(r, limit)), records(group), 'UniformOutput', false);
        values = {'topic', topic; 'reasonWords', sprintf('%d', P.screen.reasonWords); ...
            'records', strjoin(blocks, sprintf('\n\n'))};
        % Ask the model and decode its answers.
        [reply, cutOff] = complete(context, context.system, promptText('screen', values));
        anyCutOff = anyCutOff || cutOff;
        answers = asCell(parseJson(context, reply, cutOff));
        % Index the answers that have an ID.
        hasId = cellfun(@(a) isstruct(a) && ischar(getPath(a, 'id')), answers);
        answers = answers(hasId);
        ids = cellfun(@(a) a.id, answers, 'UniformOutput', false);
        % Store the result for each record of the group.
        for k = group
            % Take the answer for the record, if there is one.
            answer = [];
            match = find(strcmp(records{k}.id, ids), 1);
            if ~isempty(match)
                % Take the matching answer.
                answer = answers{match};
            end
            % Keep a score that is a number inside the scale.
            score = getPath(answer, 'score');
            valid = isnumeric(score) && isscalar(score) && ~isnan(score);
            if ~(valid && score >= P.screen.scoreMin && score <= P.screen.scoreMax)
                % Mark a missing or invalid score as NaN.
                score = NaN;
            end
            % Take the reason and the basis, with defaults for a missing answer.
            reason = firstNonEmpty({textOf(getPath(answer, 'reason')), 'no answer returned for this record'});
            basis = firstNonEmpty({textOf(getPath(answer, 'basis')), 'abstract'});
            % Mark a record without an abstract as judged by its title.
            if ~hasAbstract(records{k})
                basis = 'title_only';
            end
            % Store the screening result in the record.
            result = struct('topic', topic, 'score', score, 'reason', reason, 'basis', basis);
            records{k}.llm.screen = result;
        end
        logLine(context, '  screened %d/%d', group(end), numel(records));
    end
end

function keep = atOrAbove(records, minScore, default)
%ATORABOVE  Mark the records at or above the score limit.
%
% Inputs: records (cell array of structs); minScore (double), the limit of
%     the caller, or []; default (double), the limit of the parameter table.
% Outputs: keep (logical row), true for every record where no record was
%     screened, otherwise true where the screening score is at least the
%     limit. The function stops with an error where no record reaches the
%     limit.
% Equations: a record without a valid score has the score zero.

    keep = true(1, numel(records));
    % Keep every record where no record was screened.
    screened = cellfun(@(r) isstruct(getPath(r, 'llm', 'screen')), records);
    if ~any(screened)
        return
    end
    limit = default;
    % Use the limit of the caller where one was given.
    if ~isempty(minScore)
        limit = minScore;
    end
    % Compare each score with the limit.
    scores = cellfun(@scoreOf, records);
    keep = reshape(scores >= limit, 1, []);
    if ~any(keep)
        % Stop with the limit in the message.
        fail('No record has a screening score of at least %g.', limit);
    end
end

function [records, anyCutOff] = runExtract(context, records, hint, minScore)
%RUNEXTRACT  Extract structured content from each abstract.
%
% Inputs: context (struct); records (cell array of structs); hint (char),
%     quantities of particular interest, or ''; minScore (double), the
%     lowest screening score used, or [] for the table value
%     extract.minScore.
% Outputs: records, each record with an abstract, and with a score of at
%     least the limit where records were screened, having llm.extract, the
%     object returned by the model, with quote_verified added to each
%     quantity; anyCutOff (logical), true where a reply was cut off.
% Equations: quote_verified is true where the quote, in lower case with
%     single spaces, is part of the abstract in the same form.

    P = context.P;
    % Keep the records at or above the score limit that have an abstract.
    keep = atOrAbove(records, minScore, P.extract.minScore);
    todo = find(keep & reshape(cellfun(@hasAbstract, records), 1, []));
    hintLine = '';
    % Write the hint line where a hint was given.
    if ~isempty(hint)
        hintLine = ['Quantities of particular interest: ' hint];
    end
    anyCutOff = false;
    % Extract from each record that has an abstract.
    for number = 1:numel(todo)
        record = records{todo(number)};
        % Ask the model for the content of one abstract.
        limit = P.extract.abstractChars;   % characters
        values = {'title', record.title; 'hint', hintLine; 'abstract', abstractFor(record, limit)};
        [reply, cutOff] = complete(context, context.system, promptText('extract', values));
        % Remember a reply that was cut off.
        anyCutOff = anyCutOff || cutOff;
        % Decode the reply of the model.
        result = parseJson(context, reply, cutOff);
        if ~(isstruct(result) && isscalar(result))
            fail('The extraction reply was not a JSON object.');
        end
        % Check each quoted quantity against the abstract.
        abstract = normalizeText(record.abstract);
        quantities = asCell(getPath(result, 'quantities'));
        quantities = quantities(cellfun(@isstruct, quantities));
        % Look at each quantity.
        for q = 1:numel(quantities)
            % Mark the quote as verified where the abstract holds it.
            quote = normalizeText(textOf(getPath(quantities{q}, 'quote')));
            quantities{q}.quote_verified = ~isempty(quote) && ~isempty(strfind(abstract, quote)); %#ok<STREMP>
        end
        % Store the extraction in the record.
        result.quantities = quantities;
        record.llm.extract = result;
        records{todo(number)} = record;
        % Report the progress.
        logLine(context, '  extracted %d/%d', number, numel(todo));
    end
end

function name = surnameOf(record)
%SURNAMEOF  Return the family name of the first author of a record.
%
% Inputs: record (struct).
% Outputs: name (char); 'Unknown author' for a record without authors.
% Equations: none.

    name = '';
    authors = asCell(record.authors);
    if ~isempty(authors)
        % Split the name of the first author.
        name = splitName(authors{1});
    end
    % Use the words Unknown author where no name was found.
    if isempty(name)
        name = 'Unknown author';
    end
end

function text = escapeMarkdown(text)
%ESCAPEMARKDOWN  Put a backslash before the characters \ ` * _ < >.
%
% Inputs: text (char).
% Outputs: text (char). Square brackets and parentheses are left alone,
%     because a backslash before them starts mathematics in some Markdown
%     readers.
% Equations: none.

    text = regexprep(text, '([\\`*_<>])', '\\$1');
end

function [text, order] = linkCitations(text, records, ids)
%LINKCITATIONS  Replace bracketed IDs by linked author-year citations.
%
% Inputs: text (char), with citations such as [W1][W2] or [W1, W2]; records
%     (cell array of structs); ids (cell array of char), the ID of each
%     record.
% Outputs: text, in which each run of bracketed IDs is (Label, year; Label,
%     year), each part a link to #ref-N, and an ID that is not in ids stays
%     as [ID]; order (cell array of char), the cited IDs in the order of the
%     reference list.
% Equations: the reference list is ordered by the text key family name, tab,
%     year in five digits, tab, title, in lower case. Equal labels get the
%     letters a, b, c, ... after the year.

    runPattern = '(?:\[(?:W\d+[\s,;]*)+\][ \t]*)+';
    [runs, starts, ends] = regexp(text, runPattern, 'match', 'start', 'end');
    % Collect the known IDs in the order of their first citation.
    cited = regexp(strjoin(runs, ' '), 'W\d+', 'match');
    found = unique(cited(ismember(cited, ids)), 'stable');
    sortKeys = cell(1, numel(found));
    % Prepare one label per cited work.
    labels = cell(1, numel(found));
    for k = 1:numel(found)
        record = records{find(strcmp(found{k}, ids), 1)};
        % Write the key by which the reference list is ordered.
        sortKeys{k} = sprintf('%s\t%05d\t%s', lower(surnameOf(record)), record.year, lower(record.title));
        % Write the label of one, two or more authors.
        authors = asCell(record.authors);
        label = surnameOf(record);
        if numel(authors) == 2
            % Add the family name of the second author.
            label = [label ' & ' firstNonEmpty({splitName(authors{2}), 'Unknown author'})]; %#ok<AGROW>
        elseif numel(authors) > 2
            % Write et al. for three or more authors.
            label = [label ' et al.']; %#ok<AGROW>
        end
        % Add the year, or n.d. for an unknown year.
        labels{k} = [label ', ' yearText(record)];
    end
    % Order the references by family name, year and title.
    [~, sorted] = sort(sortKeys);
    order = found(sorted);
    labels = labels(sorted);
    % Add a letter to each label that occurs more than once.
    letters = 'abcdefghijklmnopqrstuvwxyz';
    plain = labels;
    for k = 1:numel(order)
        % Find the labels equal to this one.
        same = strcmp(plain{k}, plain);
        if sum(same) > 1
            % Number the uses of a repeated label.
            use = sum(same(1:k));
            labels{k} = [plain{k} letters(mod(use - 1, numel(letters)) + 1)];
        end
    end
    % Rebuild the text with each run replaced.
    rebuilt = '';
    position = 1;
    for r = 1:numel(runs)
        % Use each ID of the run once.
        runIds = unique(regexp(runs{r}, 'W\d+', 'match'), 'stable');
        parts = cell(1, 0);
        unknown = '';
        % Look at each ID of the run.
        for j = 1:numel(runIds)
            % Link a known ID and keep an unknown ID in brackets.
            number = find(strcmp(runIds{j}, order), 1);
            if isempty(number)
                unknown = [unknown '[' runIds{j} ']']; %#ok<AGROW>
            else
                % Write the link to the reference.
                parts{end+1} = sprintf('[%s](#ref-%d)', escapeMarkdown(labels{number}), number); %#ok<AGROW>
            end
        end
        % Join the links in one pair of parentheses and keep a space after the run.
        linked = '';
        if ~isempty(parts)
            linked = ['(' strjoin(parts, '; ') ')'];
        end
        % Keep one space where the run ended in a space or a tab.
        tail = '';
        if any(runs{r}(end) == sprintf(' \t'))
            tail = ' ';
        end
        % Add the text before the run and the replacement.
        rebuilt = [rebuilt text(position:starts(r)-1) linked unknown tail]; %#ok<AGROW>
        position = ends(r) + 1;
    end
    text = [rebuilt text(position:end)];
end

function [markdown, unknown, cutOff] = runSynthesize(context, records, topic, minScore, source)
%RUNSYNTHESIZE  Write a cited overview of the records.
%
% Inputs: context (struct); records (cell array of structs); topic (char);
%     minScore (double), the lowest screening score used, or [] for the
%     table value; source (char), the name of the input shown in the first
%     lines.
% Outputs: markdown (char), the overview with a provenance block, linked
%     citations and a reference list built from the records; unknown (cell
%     array of char), the sorted cited IDs that are not in the records;
%     cutOff (logical), true where the reply was cut off.
% Equations: records with a screening score are kept where the score is at
%     least the limit. The synthesize.maxPapers records with the largest
%     score, then the largest citation count, are sent to the model.

    P = context.P;
    % Keep the records at or above the score limit where records were screened.
    keep = atOrAbove(records, minScore, P.synthesize.minScore);
    scores = cellfun(@scoreOf, records);
    % Take the kept records and their scores.
    use = records(keep);
    scores = scores(keep);
    % Send the records with the largest score, then the most citations.
    citations = cellfun(@(r) r.citations, use);
    [~, sorted] = sortrows([-scores(:) -citations(:)]);
    use = use(sorted(1:min(end, P.synthesize.maxPapers)));
    % Read the number of authors shown for each record.
    shown = P.synthesize.authorsShown;   % names
    blocks = cell(1, numel(use));
    % Describe each record that is sent.
    for k = 1:numel(use)
        record = use{k};
        % Write the first authors, followed by et al. for a longer list.
        authors = asCell(record.authors);
        authorText = strjoin(authors(1:min(end, shown)), ', ');
        if numel(authors) > shown
            % Mark a longer list of authors.
            authorText = [authorText ' et al.']; %#ok<AGROW>
        end
        % Describe the record by ID, title, authors, year, venue, citations and abstract.
        limit = P.synthesize.abstractChars;   % characters
        blocks{k} = sprintf('[%s] %s (%s, %s, %s; %d citations)\n%s', record.id, record.title, authorText, ...
            yearText(record), record.venue, record.citations, abstractFor(record, limit));
    end
    % Ask the model for the overview.
    values = {'topic', topic; 'records', strjoin(blocks, sprintf('\n\n'))};
    [text, cutOff] = complete(context, context.system, promptText('synthesize', values));
    % List the cited IDs that are not records.
    ids = cellfun(@(r) r.id, records, 'UniformOutput', false);
    runs = regexp(text, '(?:\[(?:W\d+[\s,;]*)+\][ \t]*)+', 'match');
    unknown = setdiff(regexp(strjoin(runs, ' '), 'W\d+', 'match'), ids);
    % Return the unknown IDs as a row.
    unknown = unknown(:)';
    % Add a warning with the unknown IDs to the text.
    if ~isempty(unknown)
        text = sprintf(['%s\n\n> WARNING: the model cited ids that are not in the record set and must be ' ...
            'ignored: %s'], text, strjoin(unknown, ', '));
    end
    % Link the citations and build the reference list from the records.
    [text, order] = linkCitations(text, records, ids);
    references = cell(1, numel(order));
    for k = 1:numel(order)
        % Take the record of the reference.
        record = records{find(strcmp(order{k}, ids), 1)};
        % Write the reference without its DOI address, then the address as a link.
        body = formatReference(record, P);
        address = ['https://openalex.org/' order{k}];
        if ~isempty(record.doi)
            % Use the DOI address where the record has a DOI.
            address = ['https://doi.org/' record.doi];
            body = regexprep(body, ' https://doi\.org/.*$', '');
        end
        references{k} = sprintf('- <a id="ref-%d"></a>%s [%s](<%s>)', k, body, escapeMarkdown(address), address);
    end
    % Write the provenance block that opens the output.
    words = {'no', 'yes'};
    withAbstract = sum(cellfun(@hasAbstract, use));
    header = { ...
        sprintf('> Written by OpenAlexResearchAssistant %s.', P.package.version), ...
        sprintf('> Topic: %s', topic), ...
        sprintf('> Input: %s', source), ...
        sprintf('> Model: %s %s', context.provider, context.model), ...
        sprintf('> Generated (UTC): %s', utcStamp()), ...
        sprintf('> Records: %d read, %d sent to the model, %d of those with an abstract.', numel(records), numel(use), withAbstract), ...
        sprintf('> Reply cut off at the token limit: %s.', words{cutOff + 1}), ...
        '> An AI model wrote the text below from titles and abstracts. Check each claim against its source.', ...
        '> The bibliographic data are those of OpenAlex, unchanged, and can be wrong.'};
    % Join the block, the text and the reference list.
    lineBreak = sprintf('\n');
    markdown = [strjoin(header, lineBreak) lineBreak lineBreak text lineBreak lineBreak '## References' lineBreak lineBreak ...
        strjoin(references, lineBreak) lineBreak];
end
