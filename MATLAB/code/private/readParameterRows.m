function rows = readParameterRows()
%READPARAMETERROWS  Read shared/parameters.csv as a struct array of text fields.
%
% Inputs: none.
% Outputs: rows, a 1-by-N struct array with the char fields path, default,
%     unit, rule, class, source, tryThis and description.
% Equations: none.

    % Read every row of the parameter table as text.
    rows = readSharedCsv('parameters.csv');
end
