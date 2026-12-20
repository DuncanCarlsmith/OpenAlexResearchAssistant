function line = formatReference(record, P)
%FORMATREFERENCE  Return one line of a reference list for a record.
%
% Inputs: record (struct); P, the parameter struct. Reads
%     P.reference.maxAuthors, the number of names before et al.
% Outputs: line (char), 'Family, I. I., & Family, I. (year). Title. Venue,
%     volume(issue), first-last. https://doi.org/<doi>'. The year is n.d.
%     for a record without a year. A part without content is left out.
% Equations: none.

    names = cell(1, numel(record.authors));
    for k = 1:numel(record.authors)
        % Write the family name and the initials of the given names.
        [last, first] = splitName(record.authors{k});
        words = strsplit(first, ' ');
        words = words(~cellfun(@isempty, words));
        % Write the first letter of each given name in upper case with a period.
        firstLetters = regexp(words, '^[\s\S]', 'match', 'once');
        initials = strjoin(cellfun(@(letter) [upper(letter) '.'], firstLetters, 'UniformOutput', false), ' ');
        % Leave out the comma after a name without initials.
        names{k} = regexprep(strtrim([last ', ' initials]), ',$', '');
    end
    % Join the names, with et al. after the largest number of names.
    limit = P.reference.maxAuthors;
    if isempty(names)
        authors = 'Unknown author';
    % Write one name alone.
    elseif numel(names) == 1
        authors = names{1};
    % Join a short list with commas and an ampersand.
    elseif numel(names) <= limit
        authors = [strjoin(names(1:end-1), ', ') ', & ' names{end}];
    else
        % Write the first names of a long list, followed by et al.
        authors = [strjoin(names(1:limit), ', ') ', et al.'];
    end
    % Write the year, or n.d. for an unknown year, and the title without a final period.
    year = 'n.d.';
    if record.year > 0
        year = sprintf('%d', record.year);
    end
    % Write the authors, the year and the title.
    line = sprintf('%s (%s). %s.', authors, year, regexprep(record.title, '\.+$', ''));
    % Collect the venue, the volume with its issue, and the pages.
    source = record.venue;
    if ~isempty(record.volume)
        source = [source ', ' record.volume];
        % Put the issue in parentheses after the volume.
        if ~isempty(record.issue)
            source = [source '(' record.issue ')'];
        end
    end
    % Add the page range with a hyphen.
    if ~isempty(pageRange(record, '-'))
        source = [source ', ' pageRange(record, '-')];
    end
    % Add the source, where there is one, as its own sentence.
    if ~isempty(source)
        line = [line ' ' regexprep(source, '^[, ]+', '') '.'];
    end
    % Add the DOI address after the reference.
    if ~isempty(record.doi)
        line = [line ' https://doi.org/' record.doi];
    end
end
