function rows = parameterTable()
%PARAMETERTABLE  Return the rows of the shared parameter table.
%
% Purpose: Read shared/parameters.csv and return one row per parameter, for
%     display in a Live Script appendix and for the parameter documents.
%     Defined in Section 4 of the design proposal.
% Inputs: none.
% Outputs: rows, a 1-by-N struct array with the char fields path, default,
%     unit, rule, class, source, tryThis and description.
% Equations: none.
% Simplifications: the table is read again at every call.
% Random draw order: no random numbers are used.
% Input checks: none.
% Covering tests: tests/testParameters.m.

    % Read every row of the table as text.
    rows = readParameterRows();
end
