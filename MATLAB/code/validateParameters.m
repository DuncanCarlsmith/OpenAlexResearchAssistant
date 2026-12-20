function P = validateParameters(P)
%VALIDATEPARAMETERS  Check every parameter against its rule.
%
% Purpose: Stop a run that has an invalid parameter, with a message that has
%     the path, the value, the unit and the valid choices. Defined in
%     Section 4 of the design proposal.
% Inputs: P, the struct returned by defaultParameters, possibly changed by
%     the user.
% Outputs: P, unchanged.
% Equations: a value v with the rule "range lo hi" or "list lo hi" is valid
%     when lo <= v <= hi for every element of v.
% Simplifications: a text value with the rule "any" is not checked.
% Random draw order: no random numbers are used.
% Input checks: error OpenAlexResearchAssistant:parameter with one of these
%     messages.
%     "Parameter <path> is not in the parameter table."
%     "Parameter <path> is missing."
%     "Parameter <path> must be a number in <unit>."
%     "Parameter <path> = <v> <unit> is outside the valid range <lo> to <hi>."
%     "Parameter <path> = <v> is not one of: <options>."
% Covering tests: tests/testParameters.m.

    id = 'OpenAlexResearchAssistant:parameter';
    % Read the table and list its paths.
    rows = readParameterRows();
    paths = {rows.path};
    % List the groups of P, apart from the descriptions in P.meta.
    groups = setdiff(fieldnames(P), {'meta'});
    for g = 1:numel(groups)
        % List the parameter names of the group.
        names = fieldnames(P.(groups{g}));
        for n = 1:numel(names)
            % Reject a parameter that the table does not have.
            path = [groups{g} '.' names{n}];
            if ~any(strcmp(path, paths))
                error(id, 'Parameter %s is not in the parameter table.', path);
            end
        end
    end
    % Check the value of each row of the table.
    for k = 1:numel(rows)
        % Split the path of the row into its group and its name.
        path = rows(k).path;
        parts = strsplit(path, '.');
        % Reject a table row that P does not have.
        if ~isfield(P, parts{1}) || ~isfield(P.(parts{1}), parts{2})
            error(id, 'Parameter %s is missing.', path);
        end
        % Take the value and the words of its rule.
        value = P.(parts{1}).(parts{2});
        words = strsplit(rows(k).rule, ' ');
        kind = words{1};
        % Check a number against the limits of its rule.
        if any(strcmp(kind, {'range', 'list'}))
            % Accept an unset value only where the default is unset.
            if isempty(value) && isempty(rows(k).default)
                continue
            end
            % Reject a value that is not a number.
            if ~isnumeric(value) || isempty(value)
                error(id, 'Parameter %s must be a number in %s.', path, rows(k).unit);
            end
            % Read the limits of the rule.
            low = str2double(words{2});
            high = str2double(words{3});
            % Find the first element outside the range of the rule.
            bad = find(~(value >= low & value <= high), 1);
            if ~isempty(bad)
                error(id, 'Parameter %s = %g %s is outside the valid range %g to %g.', ...
                    path, value(bad), rows(k).unit, low, high);
            end
        % Check a text value against the options of its rule.
        elseif strcmp(kind, 'options') && ~any(strcmp(value, words(2:end)))
            error(id, 'Parameter %s = %s is not one of: %s.', ...
                path, value, strjoin(words(2:end), ', '));
        end
    end
end
