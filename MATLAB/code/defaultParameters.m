function P = defaultParameters()
%DEFAULTPARAMETERS  Return the default value of every parameter.
%
% Purpose: Build the parameter structure P that every function of the
%     package receives, so that no number is written into the code. Defined
%     in Section 4 of the design proposal.
% Inputs: none.
% Outputs: P, a struct of groups. P.(group).(name) is the default value, with
%     the unit of the table. P.meta.(group).(name) is a struct with the fields
%     unit, rule, class, source, tryThis and description.
% Equations: none.
% Simplifications: a path has two parts, group.name.
% Random draw order: no random numbers are used.
% Input checks: none.
% Covering tests: tests/testParameters.m.

    rows = readParameterRows();
    P = struct('meta', struct());
    for k = 1:numel(rows)
        % Split the path into its group and its name.
        parts = strsplit(rows(k).path, '.');
        % Store the converted default value.
        P.(parts{1}).(parts{2}) = parseParameterValue(rows(k).default, rows(k).rule);
        % Store the remaining columns as the description of the parameter.
        P.meta.(parts{1}).(parts{2}) = rmfield(rows(k), {'path', 'default'});
    end
end
