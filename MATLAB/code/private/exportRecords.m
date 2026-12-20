function exportRecords(records, base, search, metrics, P, verbose)
%EXPORTRECORDS  Write the six export files of a set of records.
%
% Inputs: records (struct array); base (char), the path of the files without
%     extension; search (struct), the description of the search; metrics
%     (struct) from computeMetrics; P, the parameter struct, of which
%     P.export.csvBom and P.package.version are read; verbose (logical,
%     optional), true to print the names of the files, default true.
% Outputs: none. Writes <base>.jsonl, <base>.bib, <base>.ris, <base>.csv,
%     <base>_refs.txt and <base>.manifest.json in UTF-8. The .bib, .ris,
%     .csv and _refs.txt files are identical byte for byte to those of the
%     Python function exportRecords.
% Equations: none.

    % Print the names of the files unless the caller chooses otherwise.
    if ~exist('verbose', 'var')
        verbose = true;
    end
    % Start with empty texts for the records and for the references.
    jsonl = '';
    references = '';
    for k = 1:numel(records)
        % Write one JSON record per line, and one reference and an empty line per record.
        jsonl = [jsonl jsonencode(records(k)) sprintf('\n')]; %#ok<AGROW>
        references = [references formatReference(records(k), P) sprintf('\n\n')]; %#ok<AGROW>
    end
    writeTextFile([base '.jsonl'], jsonl, []);
    % Write the two reference-manager files.
    writeTextFile([base '.bib'], bibtexText(records), []);
    writeTextFile([base '.ris'], risText(records), []);
    % Write the table after the byte order mark.
    bom = P.export.csvBom;   % byte
    writeTextFile([base '.csv'], csvText(records), bom);
    writeTextFile([base '_refs.txt'], references, []);
    % Write the manifest with the search, the counts and the field descriptions.
    manifest = manifestOf(records, search, metrics, P);
    writeTextFile([base '.manifest.json'], [jsonencode(manifest, 'PrettyPrint', true) sprintf('\n')], []);
    % Print the names of the files.
    if verbose
        fprintf('Wrote %s.jsonl .bib .ris .csv _refs.txt .manifest.json\n', base);
    end
end

function escaped = texEscape(text)
%TEXESCAPE  Put a backslash before the characters & % $ # _.
%
% Inputs: text (char).
% Outputs: escaped (char).
% Equations: none.

    escaped = regexprep(text, '([&%$#_])', '\\$1');
end

function keys = bibKeys(records)
%BIBKEYS  Return one BibTeX key per record.
%
% Inputs: records (struct array).
% Outputs: keys, a cell array of char. A key is the family name of the first
%     author in lower case without characters other than a to z and digits,
%     or anon, followed by the year. A repeated key gets the letter b, c, ...
% Equations: none.

    keys = cell(1, numel(records));
    used = containers.Map('KeyType', 'char', 'ValueType', 'double');
    for k = 1:numel(records)
        % Reduce the family name of the first author to letters and digits.
        last = '';
        if ~isempty(records(k).authors)
            last = splitName(records(k).authors{1});
        end
        % Keep the lower-case letters and the digits of the name.
        last = regexprep(lower(last), '[^a-z0-9]', '');
        % Use the word anon for a record without a usable name.
        if isempty(last)
            last = 'anon';
        end
        key = sprintf('%s%d', last, records(k).year);
        % Count the uses of the key and add a letter from the second use on.
        count = 1;
        if isKey(used, key)
            count = used(key) + 1;
        end
        % Store the number of uses of the key.
        used(key) = count;
        % Store the key of the record.
        if count > 1
            key = [key char('a' + count - 1)]; %#ok<AGROW>
        end
        keys{k} = key;
    end
end

function text = bibtexText(records)
%BIBTEXTEXT  Return the BibTeX text of a set of records.
%
% Inputs: records (struct array).
% Outputs: text (char), one entry per record followed by an empty line.
% Equations: none.

    % List the entry type and the venue field of each work type, the fallback last.
    types = {'article', 'article', 'journal'; 'book', 'book', 'publisher'; ...
        'book-chapter', 'incollection', 'booktitle'; 'dissertation', 'phdthesis', 'school'; ...
        '', 'misc', 'howpublished'};
    text = '';
    keys = bibKeys(records);
    % Write one entry per record.
    for k = 1:numel(records)
        r = records(k);
        % Choose the entry type and the name of the venue field.
        row = find(strcmp(r.type, types(:, 1)), 1);
        if isempty(row)
            row = size(types, 1);
        end
        % Take the entry type and the venue field of the row.
        entryType = types{row, 2};
        venueField = types{row, end};
        % Open the entry and collect the author names.
        entry = sprintf('@%s{%s,\n', entryType, keys{k});
        names = cell(1, numel(r.authors));
        for a = 1:numel(r.authors)
            % Write each author as 'family, given'.
            [last, first] = splitName(r.authors{a});
            names{a} = texEscape(last);
            if ~isempty(first)
                % Add the given names after a comma.
                names{a} = [texEscape(last) ', ' texEscape(first)];
            end
        end
        % Join the authors with the word and, then write the title.
        if ~isempty(names)
            entry = [entry sprintf('  author = {%s},\n', strjoin(names, ' and '))]; %#ok<AGROW>
        end
        entry = [entry sprintf('  title = {{%s}},\n', texEscape(r.title))]; %#ok<AGROW>
        % Add each field that is not empty.
        if r.year > 0
            entry = [entry sprintf('  year = {%d},\n', r.year)]; %#ok<AGROW>
        end
        % Write the venue under the field name of the entry type.
        if ~isempty(r.venue)
            entry = [entry sprintf('  %s = {%s},\n', venueField, texEscape(r.venue))]; %#ok<AGROW>
        end
        % Write the volume.
        if ~isempty(r.volume)
            entry = [entry sprintf('  volume = {%s},\n', r.volume)]; %#ok<AGROW>
        end
        % Write the issue as the BibTeX field number.
        if ~isempty(r.issue)
            entry = [entry sprintf('  number = {%s},\n', r.issue)]; %#ok<AGROW>
        end
        % Write the page range with a double hyphen.
        if ~isempty(pageRange(r, '--'))
            entry = [entry sprintf('  pages = {%s},\n', pageRange(r, '--'))]; %#ok<AGROW>
        end
        % Write the DOI without an address prefix.
        if ~isempty(r.doi)
            entry = [entry sprintf('  doi = {%s},\n', r.doi)]; %#ok<AGROW>
        end
        text = [text entry sprintf('}\n\n')]; %#ok<AGROW>
    end
end

function text = risText(records)
%RISTEXT  Return the RIS text of a set of records.
%
% Inputs: records (struct array).
% Outputs: text (char), one entry per record followed by an empty line.
% Equations: none.

    % List the RIS type of each work type, the fallback last, and the tag of each field.
    types = {'article', 'JOUR'; 'book', 'BOOK'; 'book-chapter', 'CHAP'; ...
        'dissertation', 'THES'; 'preprint', 'UNPB'; '', 'GEN'};
    tags = {'JO', 'venue'; 'VL', 'volume'; 'IS', 'issue'; 'SP', 'first_page'; 'EP', 'last_page'};
    text = '';
    % Write one entry per record.
    for k = 1:numel(records)
        r = records(k);
        % Choose the RIS type of the record.
        row = find(strcmp(r.type, types(:, 1)), 1);
        if isempty(row)
            row = size(types, 1);
        end
        % Open the entry with its type.
        entry = sprintf('TY  - %s\n', types{row, 2});
        for a = 1:numel(r.authors)
            % Write one AU line per author, without a comma after a single name.
            [last, first] = splitName(r.authors{a});
            name = last;
            if ~isempty(first)
                % Add the given names after a comma.
                name = [last ', ' first];
            end
            entry = [entry sprintf('AU  - %s\n', name)]; %#ok<AGROW>
        end
        % Write the title and the year.
        entry = [entry sprintf('TI  - %s\n', r.title)]; %#ok<AGROW>
        if r.year > 0
            entry = [entry sprintf('PY  - %d\n', r.year)]; %#ok<AGROW>
        end
        % Look at each field that has a RIS tag.
        for t = 1:size(tags, 1)
            % Add each field that is not empty.
            value = r.(tags{t, 2});
            if ~isempty(value)
                entry = [entry sprintf('%s  - %s\n', tags{t, 1}, value)]; %#ok<AGROW>
            end
        end
        % Write the abstract and the DOI with its address.
        if ~isempty(r.abstract)
            entry = [entry sprintf('AB  - %s\n', r.abstract)]; %#ok<AGROW>
        end
        % Write the DOI and its address as the link of the entry.
        if ~isempty(r.doi)
            entry = [entry sprintf('DO  - %s\nUR  - https://doi.org/%s\n', r.doi, r.doi)]; %#ok<AGROW>
        end
        text = [text entry sprintf('ER  - \n\n')]; %#ok<AGROW>
    end
end

function field = csvField(value)
%CSVFIELD  Return one value as a CSV field.
%
% Inputs: value, a char, a number, a logical or a cell array of char.
% Outputs: field (char). A cell array is joined with '; '. A logical is true
%     or false. A field with a comma, a double quote or a line break is put
%     in double quotes, with each double quote doubled.
% Equations: none.

    % Convert the value to text.
    if iscell(value)
        field = strjoin(value, '; ');
    elseif islogical(value)
        % Write a logical value as the word true or false.
        words = {'false', 'true'};
        field = words{value + 1};
    elseif isnumeric(value)
        % Write a number without decimals.
        field = sprintf('%d', value);
    else
        field = value;
    end
    % Quote a field that has a separator, a quote or a line break.
    if ~isempty(regexp(field, '[,"\r\n]', 'once'))
        field = ['"' strrep(field, '"', '""') '"'];
    end
end

function text = csvText(records)
%CSVTEXT  Return the CSV text of a set of records.
%
% Inputs: records (struct array).
% Outputs: text (char), a header line and one line per record, with the
%     columns that shared/record_fields.csv marks with inCsv true.
% Equations: none.

    % Read the names of the columns from the shared field table.
    rows = readSharedCsv('record_fields.csv');
    columns = {rows(strcmp({rows.inCsv}, 'true')).name};
    text = [strjoin(columns, ',') sprintf('\n')];
    % Write one line per record.
    for k = 1:numel(records)
        % Write the fields of one record as one line.
        fields = cellfun(@(c) csvField(records(k).(c)), columns, 'UniformOutput', false);
        text = [text strjoin(fields, ',') sprintf('\n')]; %#ok<AGROW>
    end
end

function manifest = manifestOf(records, search, metrics, P)
%MANIFESTOF  Return the manifest of an export as a struct.
%
% Inputs: records (struct array); search (struct); metrics (struct); P, the
%     parameter struct.
% Outputs: manifest (struct) with the tool name and version, the UTC time,
%     the source, the search, the record counts, the metrics, the field
%     descriptions and the guidance for models.
% Equations: none.

    % Read the field descriptions from the shared folder.
    rows = readSharedCsv('record_fields.csv');
    fields = struct();
    for k = 1:numel(rows)
        % Store the description under the field name.
        fields.(rows(k).name) = rows(k).description;
    end
    % Read the guidance lines from the shared folder.
    guidance = regexp(fileread(fullfile(sharedFolder(), 'model_guidance.txt')), '\r?\n', 'split');
    guidance = guidance(~cellfun(@isempty, guidance));
    % Count the records with an abstract.
    withAbstract = 0;
    if ~isempty(records)
        withAbstract = sum([records.has_abstract]);
    end
    % Store the parts of the manifest in the order of the Python version.
    manifest = struct( ...
        'tool', sprintf('OpenAlexResearchAssistant %s (MATLAB)', P.package.version), ...
        'generated_at_utc', utcStamp(), ...
        'source', 'OpenAlex (https://openalex.org), data licensed CC0', ...
        'search', search, ...
        'record_count', numel(records), ...
        'records_with_abstract', withAbstract, ...
        'metrics_note', 'Metrics describe only the retrieved records, not the full record of an author.', ...
        'metrics', metrics, ...
        'files_note', 'The .jsonl file has one JSON record per line with the fields below.', ...
        'fields', fields, ...
        'guidance_for_models', {guidance});
end
