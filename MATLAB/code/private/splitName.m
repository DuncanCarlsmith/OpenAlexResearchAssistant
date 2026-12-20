function [last, first] = splitName(full)
%SPLITNAME  Split a display name into family name and given names.
%
% Inputs: full (char), for example 'Niels Henrik Bohr' or 'Bohr, Niels'.
% Outputs: last and first (char). A name with a comma is split at the first
%     comma. Otherwise the last word is the family name.
% Equations: none.

    full = strtrim(full);
    comma = find(full == ',', 1);
    if ~isempty(comma)
        % Split a name of the form 'family, given' at the comma.
        last = strtrim(full(1:comma-1));
        first = strtrim(full(comma+1:end));
        return
    end
    % Take the last word as the family name.
    words = strsplit(full, ' ');
    words = words(~cellfun(@isempty, words));
    if numel(words) <= 1
        % Return a single word as the family name.
        last = full;
        first = '';
    else
        % Take the last word as the family name and the rest as given names.
        last = words{end};
        first = strjoin(words(1:end-1), ' ');
    end
end
