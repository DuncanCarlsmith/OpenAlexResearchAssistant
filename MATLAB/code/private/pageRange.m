function range = pageRange(record, separator)
%PAGERANGE  Return the page range of a record.
%
% Inputs: record (struct); separator (char) placed between the two pages.
% Outputs: range (char), 'first<separator>last' where both pages exist and
%     differ, the first page alone otherwise.
% Equations: none.

    first = record.first_page;
    last = record.last_page;
    if ~isempty(first) && ~isempty(last) && ~strcmp(first, last)
        % Join the two pages with the separator.
        range = [first separator last];
    else
        range = first;
    end
end
