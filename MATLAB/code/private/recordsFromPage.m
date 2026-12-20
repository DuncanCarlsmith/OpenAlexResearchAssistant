function [records, count] = recordsFromPage(text, origin)
%RECORDSFROMPAGE  Turn the text of one OpenAlex page into records.
%
% Inputs: text (char), the JSON text of a reply of the works endpoint;
%     origin (char), one of search, semantic, snowball_refs and
%     snowball_cites.
% Outputs: records, a 1-by-N struct array with the fields of
%     shared/record_fields.csv, or struct([]) for a page without works;
%     count (double), the number of matching works in meta.count, or 0.
% Equations: none. Of the HTML entities only &lt; &gt; &quot; &#39; and
%     &amp; are replaced in an abstract. Stops with the error
%     OpenAlexResearchAssistant:search "OpenAlex reply was not valid JSON."

    % Rebuild the abstracts from the raw text, because jsondecode changes the word keys.
    [stripped, abstracts] = pullAbstracts(text);
    try
        % Decode the reply and take its list of results.
        data = jsondecode(stripped);
        works = asCell(data.results);
    catch
        error('OpenAlexResearchAssistant:search', 'OpenAlex reply was not valid JSON.');
    end
    % Flatten each work into a record.
    parsed = cell(1, numel(works));
    for k = 1:numel(works)
        parsed{k} = parseWork(works{k}, origin, abstracts);
    end
    % Join the records.
    records = [parsed{:}];
    if isempty(parsed)
        records = struct([]);
    end
    % Read the count of matching works.
    count = numberOf(getPath(data, 'meta', 'count'));
end

function [stripped, abstracts] = pullAbstracts(raw)
%PULLABSTRACTS  Rebuild every abstract of a page and remove its index.
%
% Inputs: raw (char), the JSON text of a page.
% Outputs: stripped (char), the text with each inverted index replaced by its
%     number k; abstracts, a cell array with abstract k as char.
% Equations: none.

    % Find the end of each abstract_inverted_index key.
    [~, keyEnds] = regexp(raw, '"abstract_inverted_index"\s*:\s*', 'start', 'end');
    abstracts = cell(1, 0);
    pieces = cell(1, 0);
    % Start at the first character of the text.
    position = 1;
    for k = 1:numel(keyEnds)
        first = keyEnds(k) + 1;
        % Leave a value that is not an object, such as null, in place.
        if first > numel(raw) || raw(first) ~= '{'
            continue
        end
        % Rebuild the abstract and replace the object by the abstract number.
        [abstracts{end+1}, last] = parseInverted(raw, first); %#ok<AGROW>
        pieces{end+1} = [raw(position:keyEnds(k)) sprintf('%d', numel(abstracts))]; %#ok<AGROW>
        position = last + 1;
    end
    % Join the pieces and the rest of the text.
    stripped = [pieces{:} raw(position:end)];
end

function [text, last] = parseInverted(raw, first)
%PARSEINVERTED  Rebuild one abstract from an inverted index in JSON text.
%
% Inputs: raw (char), the JSON text; first (double), the index of the
%     opening brace of the inverted index.
% Outputs: text (char), the words in position order joined by single spaces,
%     with tags of the form <...> removed and five HTML entities replaced;
%     last (double), the index of the closing brace.
% Equations: word w with positions p1, p2, ... is placed at each p of a list
%     that has one entry per position; empty entries are left out.

    n = numel(raw);
    k = first + 1;
    last = n;
    % Start with an empty list of words.
    words = cell(1, 0);
    while k <= n
        if raw(k) == '}'
            % Stop at the closing brace of the index.
            last = k;
            break
        elseif raw(k) == '"'
            % Find the closing quote of the word, stepping over escaped characters.
            stop = k + 1;
            while stop <= n && raw(stop) ~= '"'
                stop = stop + 1 + (raw(stop) == '\');
            end
            % Decode the escapes of the word with jsondecode.
            word = jsondecode(['"' raw(k+1:stop-1) '"']);
            % Read the positions between the next pair of square brackets.
            open = stop + find(raw(stop+1:end) == '[', 1);
            close = open + find(raw(open+1:end) == ']', 1);
            places = sscanf(raw(open+1:close-1), '%d,');
            % Lengthen the list to the last position and place the word.
            words(end+1:max([places(:); -1])+1) = {''};
            words(places+1) = {word};
            k = close + 1;
        else
            % Step over a character between two words.
            k = k + 1;
        end
    end
    % Join the words that are not empty and remove tags.
    text = strjoin(words(~cellfun(@isempty, words)), ' ');
    text = regexprep(text, '<[^>]+>', '');
    % Replace the five HTML entities, the ampersand last.
    entities = {'&lt;', '<'; '&gt;', '>'; '&quot;', '"'; '&#39;', ''''; '&amp;', '&'};
    for e = 1:size(entities, 1)
        text = strrep(text, entities{e, 1}, entities{e, 2});
    end
    % Reduce each run of white space to one space.
    text = strtrim(regexprep(text, '\s+', ' '));
end

function record = parseWork(work, origin, abstracts)
%PARSEWORK  Flatten one decoded OpenAlex work into a record.
%
% Inputs: work (struct), one element of the results of a page, with the
%     abstract number in abstract_inverted_index; origin (char); abstracts
%     (cell array of char) from pullAbstracts.
% Outputs: record (struct) with the fields of shared/record_fields.csv.
% Equations: none.

    % Collect the author names that are not empty.
    authors = cellfun(@(a) textOf(getPath(a, 'author', 'display_name')), ...
        asCell(getPath(work, 'authorships')), 'UniformOutput', false);
    authors = authors(~cellfun(@isempty, authors));
    % Take the abstract with the number left by pullAbstracts.
    abstract = '';
    number = getPath(work, 'abstract_inverted_index');
    if isnumeric(number) && isscalar(number)
        % Take the abstract with that number.
        abstract = abstracts{number};
    end
    % Take the PDF address, or the landing page where no PDF is listed.
    oaUrl = textOf(getPath(work, 'best_oa_location', 'pdf_url'));
    if isempty(oaUrl)
        oaUrl = textOf(getPath(work, 'best_oa_location', 'landing_page_url'));
    end
    % Collect the keyword names that are not empty.
    keywords = cellfun(@(k) textOf(getPath(k, 'display_name')), ...
        asCell(getPath(work, 'keywords')), 'UniformOutput', false);
    keywords = keywords(~cellfun(@isempty, keywords));
    % Read the retraction mark as a logical value.
    retracted = getPath(work, 'is_retracted');
    % Shorten the addresses of the referenced and the related works to IDs.
    referenced = cellfun(@shortId, asCell(getPath(work, 'referenced_works')), 'UniformOutput', false);
    related = cellfun(@shortId, asCell(getPath(work, 'related_works')), 'UniformOutput', false);
    % Store the fields in the order of shared/record_fields.csv, each list inside one cell.
    record = struct( ...
        'id', shortId(getPath(work, 'id')), ...
        'doi', regexprep(textOf(getPath(work, 'doi')), '^https?://(dx\.)?doi\.org/', ''), ...
        'title', textOf(getPath(work, 'title')), ...
        'authors', {authors}, ...
        'year', numberOf(getPath(work, 'publication_year')), ...
        'venue', textOf(getPath(work, 'primary_location', 'source', 'display_name')), ...
        'type', textOf(getPath(work, 'type')), ...
        'citations', numberOf(getPath(work, 'cited_by_count')), ...
        'volume', textOf(getPath(work, 'biblio', 'volume')), ...
        'issue', textOf(getPath(work, 'biblio', 'issue')), ...
        'first_page', textOf(getPath(work, 'biblio', 'first_page')), ...
        'last_page', textOf(getPath(work, 'biblio', 'last_page')), ...
        'abstract', abstract, ...
        'has_abstract', ~isempty(abstract), ...
        'topic', textOf(getPath(work, 'primary_topic', 'display_name')), ...
        'keywords', {keywords}, ...
        'language', textOf(getPath(work, 'language')), ...
        'is_retracted', islogical(retracted) && isscalar(retracted) && retracted, ...
        'oa_url', oaUrl, ...
        'referenced_works', {referenced}, ...
        'related_works', {related}, ...
        'origin', origin, ...
        'cited_by_set', 0);
end

function value = getPath(value, varargin)
%GETPATH  Follow a chain of field names through nested structs.
%
% Inputs: value, a decoded JSON value; then the field names in order.
% Outputs: value at the end of the chain, or [] where a step is missing.
% Equations: none.

    for k = 1:numel(varargin)
        % Stop at a value that is not a scalar struct with the field.
        if ~(isstruct(value) && isscalar(value) && isfield(value, varargin{k}))
            value = [];
            return
        end
        value = value.(varargin{k});
    end
end

function text = textOf(value)
%TEXTOF  Return a value if it is text, and an empty text otherwise.
%
% Inputs: value, any decoded JSON value.
% Outputs: text (char row, '' for no text).
% Equations: none.

    text = '';
    if ischar(value) && ~isempty(value)
        text = value(:)';
    end
end

function number = numberOf(value)
%NUMBEROF  Return a value if it is a scalar number, and zero otherwise.
%
% Inputs: value, any decoded JSON value.
% Outputs: number (double).
% Equations: none.

    number = 0;
    if isnumeric(value) && isscalar(value) && ~isnan(value)
        number = double(value);
    end
end

function list = asCell(value)
%ASCELL  Return a decoded JSON array as a row cell array.
%
% Inputs: value, [] or a cell array, a struct array or a char.
% Outputs: list, a 1-by-N cell array with one element per array element.
% Equations: none.

    if isempty(value)
        list = cell(1, 0);
    elseif iscell(value)
        % Return a cell array as a row.
        list = value(:)';
    elseif ischar(value)
        list = {value};
    else
        % Return each element of a struct array in its own cell.
        list = num2cell(value(:))';
    end
end

function id = shortId(address)
%SHORTID  Return the part of an OpenAlex address after the last slash.
%
% Inputs: address (char) such as 'https://openalex.org/W1', or another value.
% Outputs: id (char), for example 'W1'; '' for a value that is not text.
% Equations: none.

    id = regexprep(textOf(address), '^.*/', '');
end
