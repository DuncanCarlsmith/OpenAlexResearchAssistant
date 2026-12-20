function rows = readSharedCsv(name)
%READSHAREDCSV  Read one CSV file of the shared folder as a struct array.
%
% Inputs: name (char), the file name, for example 'parameters.csv'.
% Outputs: rows, a 1-by-N struct array with one char field per column, named
%     by the first line of the file.
% Equations: none.

    % Read the file and split it into lines that are not empty.
    text = fileread(fullfile(sharedFolder(), name));
    lines = regexp(text, '\r?\n', 'split');
    lines = lines(~cellfun(@isempty, lines));
    % Take the column names from the first line.
    names = splitCsvLine(lines{1});
    rows = struct([]);
    for k = 2:numel(lines)
        % Store each field of the line under its column name.
        fields = splitCsvLine(lines{k});
        for j = 1:numel(names)
            rows(k-1).(names{j}) = fields{j};
        end
    end
end

function fields = splitCsvLine(line)
%SPLITCSVLINE  Split one CSV line into its fields.
%
% Inputs: line, a char row. A field that has a comma is in double quotes.
% Outputs: fields, a 1-by-M cell array of char, without the quotes.
% Equations: none.

    % Match each field, quoted or bare, after the line start or a comma.
    tokens = regexp(line, '(?:^|,)("[^"]*"|[^,]*)', 'tokens');
    fields = cellfun(@(t) t{1}, tokens, 'UniformOutput', false);
    % Remove the surrounding quotes of a quoted field.
    fields = regexprep(fields, '^"(.*)"$', '$1');
end
