function key = findKey(name)
%FINDKEY  Return an API key from the environment or from the keys folder.
%
% Purpose: Keep API keys outside the project folder, and accept the forms in
%     which users commonly store a key: the key alone, the key in quotes, or
%     a line NAME=key with or without quotes.
% Inputs: name (char), the name of an environment variable, for example
%     OPENALEX_API_KEY.
% Outputs: key (char), the value of the environment variable; where that is
%     not set, the first line of the file <name>.txt in the folder keys
%     beside the project folder; '' where neither exists. A leading
%     "NAME=" or "export NAME=" is removed, and so are quotes (straight or
%     curly) and spaces around the key.
% Equations: none.
% Simplifications: a key is taken to consist of letters, digits, and the
%     characters - _ . : + / = ~, which covers the keys of OpenAlex,
%     Anthropic and OpenAI.
% Random draw order: no random numbers are used.
% Input checks: "The key under the name <name> (<place>) holds a character
%     that a key cannot have, at position <n> after quotes and a leading
%     NAME= were removed. Store the key alone on one line." The key is not
%     part of the message.
% Covering tests: tests/testKeys.m, for a key in an environment variable
%     and for the removal of a name and of quotes and the refusal of a
%     stored text. The branch that
%     reads the key file has no test, because the folder keys beside the
%     project folder can hold the keys of the user, which a test must not
%     read or change.

    % Take the key from the environment where it is set.
    place = 'environment variable';
    text = strtrim(getenv(name));
    if isempty(text)
        % Read the first line of the key file beside the project folder.
        place = 'key file';
        containerFolder = fileparts(fileparts(sharedFolder()));
        file = fullfile(containerFolder, 'keys', [name '.txt']);
        % Take the first line of the file where the file exists.
        if exist(file, 'file')
            text = strtrim(regexp(strtrim(fileread(file)), '^[^\r\n]*', 'match', 'once'));
        end
    end
    % Remove a leading "NAME=" or "export NAME=".
    key = regexprep(text, '^(export\s+)?[A-Za-z_][A-Za-z0-9_]*\s*=\s*', '');
    % Remove quotes, spaces and any other character that cannot start or end a key.
    key = regexprep(key, '^[^A-Za-z0-9_\-]+|[^A-Za-z0-9_\-.:+/=~]+$', '');
    % Stop where a character inside the key cannot be part of a key, without showing the key.
    bad = regexp(key, '[^A-Za-z0-9_\-.:+/=~]', 'once');
    if ~isempty(bad)
        error('OpenAlexResearchAssistant:key', ['The key under the name %s (%s) holds a character that a key cannot have, ' ...
            'at position %d after quotes and a leading NAME= were removed. Store the key alone on one line.'], name, place, bad);
    end
end
