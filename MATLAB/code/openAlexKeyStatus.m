function status = openAlexKeyStatus(names)
%OPENALEXKEYSTATUS  Report which API keys the package can find, without the keys.
%
% Purpose: Let a user or a script learn before a live run whether a key is
%     available, and from where it is read, without a key being returned,
%     printed or stored. Requested by Duncan Carlsmith on 20 December 2026.
% Inputs: names (cell array of char, optional), the names of the environment
%     variables to look for. By default OPENALEX_API_KEY, ANTHROPIC_API_KEY
%     and OPENAI_API_KEY.
% Outputs: status, a 1-by-N struct array with the fields name (char), found
%     (logical) and source (char). The source is 'environment variable',
%     'key file' (the file <name>.txt in the folder keys beside the project
%     folder) or 'not found'. The words ', not usable' follow where the key
%     holds a character that a key cannot have, and found is then false. No
%     field holds a key or a part of a key.
% Equations: none.
% Simplifications: a key is found where its text is not empty. The function
%     sends no request, so a wrong or expired key is reported as found.
% Random draw order: no random numbers are used.
% Input checks: "names must be a cell array of character vectors." The
%     Python function has the message "names must be a list of texts.",
%     because the types of the two languages differ.
% Covering tests: tests/testKeys.m.

    % Use the three names of the package where none is given.
    if nargin < 1
        names = {'OPENALEX_API_KEY', 'ANTHROPIC_API_KEY', 'OPENAI_API_KEY'};
    end
    % Stop on an input that is not a list of names.
    if ~iscellstr(names) %#ok<ISCLSTR>
        error('openAlexKeyStatus:input', 'names must be a cell array of character vectors.');
    end
    % Start with an empty result.
    status = struct('name', {}, 'found', {}, 'source', {});
    for k = 1:numel(names)
        try
            % Look for the key as findKey does, in the environment and then in the key file.
            key = findKey(names{k});
            usable = true;
        catch
            % Note a key that findKey refuses because of a character that a key cannot have.
            key = 'x';
            usable = false;
        end
        % Name the place in which the key was found.
        if isempty(key)
            source = 'not found';
        % Name the environment as the source where the variable is set.
        elseif ~isempty(strtrim(getenv(names{k})))
            source = 'environment variable';
        else
            % Name the key file as the source where the environment has none.
            source = 'key file';
        end
        % Add the words not usable for a key that findKey refused.
        if ~usable
            source = [source ', not usable'];
        end
        % Record the name, the result and the source, and never the key.
        status(end + 1) = struct('name', names{k}, 'found', usable && ~isempty(key), 'source', source); %#ok<AGROW>
    end
end
