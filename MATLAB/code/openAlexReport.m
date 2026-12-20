function out = openAlexReport(file, varargin)
%OPENALEXREPORT  Write a Markdown file as an HTML page.
%
% Purpose: Give the synthesis written by openAlexAnalyze, or any Markdown
%     file of the same kind, as a page that opens in any browser, with each
%     citation as a link to its reference and each reference as a link to
%     the work. The page is written by this function alone, without a model
%     and without another program. A browser prints the page to PDF. Defined
%     in Section 3 of the design proposal, Stage S3, and changed by decision
%     D23. The Python function openAlexReport has the same steps and writes
%     the same HTML, byte for byte.
% Inputs: file (char), the path of a Markdown file. Options as name-value
%     pairs: 'Title' (char), the title of the page, by default the first
%     top-level heading, then the file name; 'Output' (char), the base path
%     of the output file, by default the input path without its ending;
%     'Parameters' (struct), a parameter struct, by default
%     defaultParameters(); 'Verbose' (logical), default true.
% Outputs: out (struct) with html (char, the path of the HTML file).
% Equations: see the local functions markdownToHtml and inlineHtml.
% Simplifications: the Markdown forms converted are those of a synthesis
%     and a few more (see markdownToHtml). Bold and italic marks are not
%     converted across a link or a code span. Underscores are not marks. Raw
%     HTML is shown as text, except the reference anchors of a synthesis. No
%     PDF file is written. A relative output path is joined to the current
%     folder without removing '..' parts, which Python removes.
% Random draw order: no random numbers are used.
% Input checks: error OpenAlexResearchAssistant:report with the message
%     'Markdown file not found: <file>'. The parameter messages of
%     validateParameters also apply.
% Covering tests: tests/testReport.m.

    % Read the options.
    parser = inputParser;
    parser.FunctionName = 'openAlexReport';
    % Give the title and the output path their default, an empty text.
    parser.addParameter('Title', '');
    parser.addParameter('Output', '');
    % Use the parameter table and print progress unless the caller chooses otherwise.
    parser.addParameter('Parameters', []);
    parser.addParameter('Verbose', true);
    parser.parse(varargin{:});
    % Take the parsed options.
    o = parser.Results;
    % Start from the parameter table and check it.
    P = o.Parameters;
    if isempty(P)
        P = defaultParameters();
    end
    % Check every parameter against its rule.
    validateParameters(P);
    if exist(file, 'file') ~= 2
        error('OpenAlexResearchAssistant:report', 'Markdown file not found: %s', file);
    end
    % Convert the Markdown text to the lines of the page body.
    body = markdownToHtml(fileread(file), P);
    [folder, stem] = fileparts(file);
    pageTitle = titleOf(body, stem);
    % Use the title of the caller where one was given.
    if ~isempty(o.Title)
        pageTitle = escapeHtml(o.Title);
    end
    style = strtrim(fileread(fullfile(sharedFolder(), 'report_style.css')));
    % Write the page with its head, the style and the body.
    page = [{'<!DOCTYPE html>', '<html lang="en">', '<head>', '<meta charset="utf-8">', ...
        '<meta name="viewport" content="width=device-width, initial-scale=1">', ...
        sprintf('<meta name="generator" content="OpenAlexResearchAssistant %s">', P.package.version), ...
        sprintf('<title>%s</title>', pageTitle), '<style>', style, '</style>', '</head>', '<body>', '<main>'}, ...
        body, {'</main>', '</body>', '</html>'}];
    lineBreak = sprintf('\n');
    base = fullfile(folder, stem);
    % Use the base path of the caller where one was given.
    if ~isempty(o.Output)
        base = o.Output;
    end
    % Write the page to the HTML file.
    htmlPath = absolutePath([base '.html']);
    writeTextFile(htmlPath, [strjoin(page, lineBreak) lineBreak], []);
    logLine(o.Verbose, 'Wrote %s', htmlPath);
    % Return the path of the page.
    out = struct('html', htmlPath);
end

function logLine(verbose, varargin)
%LOGLINE  Print one progress line when the report is verbose.
%
% Inputs: verbose (logical); a format and its arguments, as for sprintf.
% Outputs: none.
% Equations: none.

    if verbose
        fprintf('%s\n', sprintf(varargin{:}));
    end
end

function full = absolutePath(path)
%ABSOLUTEPATH  Return a path that starts at the root of the file system.
%
% Inputs: path (char).
% Outputs: full (char), the path itself where it starts with a separator or
%     a drive letter, otherwise the path joined to the current folder.
% Equations: none.

    full = path;
    if isempty(regexp(path, '^([/\\]|[A-Za-z]:)', 'once'))
        full = fullfile(pwd, path);
    end
end

function text = escapeHtml(text)
%ESCAPEHTML  Replace the characters that have a meaning in HTML.
%
% Inputs: text (char).
% Outputs: text (char), with &, <, > and the double quote written as
%     entities.
% Equations: none.

    text = strrep(strrep(strrep(strrep(text, '&', '&amp;'), '<', '&lt;'), '>', '&gt;'), '"', '&quot;');
end

function text = emphasis(text)
%EMPHASIS  Convert Markdown bold and italic marks in escaped text.
%
% Inputs: text (char), already escaped for HTML.
% Outputs: text (char), with **x** as <strong>x</strong> and *x* as
%     <em>x</em>.
% Equations: none.

    text = regexprep(text, '\*\*([^\n]+?)\*\*', '<strong>$1</strong>');
    text = regexprep(text, '\*([^*\s](?:[^*]*[^*\s])?)\*', '<em>$1</em>');
end

function html = inlineHtml(text)
%INLINEHTML  Convert the Markdown of one run of text to HTML.
%
% Inputs: text (char), Markdown without block structure.
% Outputs: html (char). Code spans, reference anchors, links, addresses in
%     angle brackets and escaped punctuation marks are converted first. The
%     text between them is escaped, then bold and italic marks are
%     converted.
% Equations: a link is written as a link where its target starts with
%     http://, https://, mailto: or #. Otherwise only its label is written.
%     A space in a target is written as %20.

    tokenPattern = ['`[^`]+`|<a id="[A-Za-z0-9_-]+"></a>|\[(?:\\[^\n]|[^\]\\])*\]\((?:<[^>\n]*>|[^)\s]*)\)' ...
        '|<https?://[^>\s]+>|\\[!-/:-@\[-`{-~]'];
    linkPattern = '^\[((?:\\[^\n]|[^\]\\])*)\]\(<?([^\n]*?)>?\)$';
    anchorStart = '<a id=';
    % List the starts of the targets that are written as links.
    safeStarts = {'http://', 'https://', 'mailto:', '#'};
    % Find the inline elements that are taken out before the rest is escaped.
    [tokens, starts, ends] = regexp(text, tokenPattern, 'match', 'start', 'end');
    pieces = cell(1, 2 * numel(tokens) + 1);
    position = 1;
    % Convert each inline element and the plain text before it.
    for k = 1:numel(tokens)
        pieces{2 * k - 1} = emphasis(escapeHtml(text(position:starts(k) - 1)));
        token = tokens{k};
        % Move the position to the character after the element.
        position = ends(k) + 1;
        if token(1) == '`'
            % Write a code span without further conversion.
            piece = ['<code>' escapeHtml(token(2:end - 1)) '</code>'];
        elseif strncmp(token, anchorStart, numel(anchorStart))
            % Keep a reference anchor as it is.
            piece = token;
        elseif token(1) == '['
            % Split a link into its label and its target.
            parts = regexp(token, linkPattern, 'tokens', 'once');
            label = parts{1};
            target = '';
            % Take the target where the link has one.
            if numel(parts) > 1
                target = parts{2};
            end
            piece = inlineHtml(label);
            % Write a link where the target is a web, mail or page address.
            if any(cellfun(@(start) strncmp(target, start, numel(start)), safeStarts))
                % Write a space in the target as a percent code.
                target = escapeHtml(strrep(target, ' ', '%20'));
                piece = ['<a href="' target '">' piece '</a>'];
            end
        elseif token(1) == '<'
            % Write an address in angle brackets as a link to itself.
            address = escapeHtml(token(2:end - 1));
            piece = ['<a href="' address '">' address '</a>'];
        else
            % Write an escaped punctuation mark without its backslash.
            piece = escapeHtml(token(2:end));
        end
        pieces{2 * k} = piece;
    end
    % Convert the plain text after the last element.
    pieces{end} = emphasis(escapeHtml(text(position:end)));
    html = [pieces{:}];
end

function parts = cellsOf(line)
%CELLSOF  Split one line of a Markdown table into its cells.
%
% Inputs: line (char).
% Outputs: parts (cell row of char), the cell texts without surrounding
%     spaces.
% Equations: none.

    line = strtrim(line);
    % Remove the bar at the start and at the end.
    if ~isempty(line) && line(1) == '|'
        line = line(2:end);
    end
    if ~isempty(line) && line(end) == '|'
        % Remove the bar at the end.
        line = line(1:end - 1);
    end
    parts = strtrim(regexp(line, '\|', 'split'));
end

function [out, state] = closeItem(out, state)
%CLOSEITEM  Write the text of the open list item.
%
% Inputs: out (cell row of char), the HTML lines; state (struct), the open
%     blocks.
% Outputs: out with the line of the item added; state without item lines.
% Equations: none.

    if ~isempty(state.item)
        out{end + 1} = ['<li>' inlineHtml(strjoin(state.item, ' '))];
        state.item = {};
    end
end

function out = endItem(out)
%ENDITEM  Close the last written list item.
%
% Inputs: out (cell row of char), the HTML lines.
% Outputs: out, with the closing tag on the line of the item, or on its own
%     line where a list follows the item text.
% Equations: none.

    itemStart = '<li>';
    if strncmp(out{end}, itemStart, numel(itemStart))
        out{end} = [out{end} '</li>'];
    else
        % Write the closing tag on its own line.
        out{end + 1} = '</li>';
    end
end

function [out, state] = closeLists(out, state, depth)
%CLOSELISTS  Close the lists that are deeper than a depth.
%
% Inputs: out (cell row of char); state (struct); depth (double), the
%     number of lists that stay open.
% Outputs: out with the closing lines added; state with the lists removed.
% Equations: none.

    [out, state] = closeItem(out, state);
    while numel(state.lists) > depth
        % End the last item and its list.
        out = endItem(out);
        out{end + 1} = ['</' state.lists{end} '>']; %#ok<AGROW>
        state.lists(end) = [];
    end
end

function [out, state] = flushBlocks(out, state)
%FLUSHBLOCKS  Write the open paragraph, block quote and lists.
%
% Inputs: out (cell row of char); state (struct).
% Outputs: out with the lines of the open blocks added; state without open
%     blocks.
% Equations: none.

    lineBreak = sprintf('\n');
    if ~isempty(state.paragraph)
        out{end + 1} = ['<p>' inlineHtml(strjoin(state.paragraph, lineBreak)) '</p>'];
        % Empty the paragraph.
        state.paragraph = {};
    end
    if ~isempty(state.quote)
        % Write the lines of a block quote in one paragraph with line breaks.
        quoted = cellfun(@inlineHtml, state.quote, 'UniformOutput', false);
        out = [out {'<blockquote>', ['<p>' strjoin(quoted, ['<br>' lineBreak]) '</p>'], '</blockquote>'}];
        state.quote = {};
    end
    % Close every open list.
    [out, state] = closeLists(out, state, 0);
end

function out = markdownToHtml(markdown, P)
%MARKDOWNTOHTML  Convert Markdown text to the lines of an HTML body.
%
% Inputs: markdown (char); P (struct), the parameters.
% Outputs: out (cell row of char), HTML lines. Headings, paragraphs, block
%     quotes, nested lists with bullets or numbers, fenced code, tables and
%     rules are converted.
% Equations: the depth of a list item is the whole number of pairs of spaces
%     before its mark, at most one more than the depth of the item before
%     it. A tab at the start of a line counts as report.tabWidth spaces.

    itemPattern = '^(\s*)([-*+]|\d+[.)])\s+(.*)$';
    rulePattern = '^\s*(-{3,}|\*{3,}|_{3,})\s*$';
    dividerPattern = '^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$';
    % Set the mark of fenced code and the line break.
    fenceMark = '```';
    lineBreak = sprintf('\n');
    out = {};
    % Start without lines and without open blocks.
    state = struct('paragraph', {{}}, 'quote', {{}}, 'lists', {{}}, 'item', {{}}, 'inCode', false, 'code', {{}});
    % Split the text into lines with any kind of line end.
    markdown = strrep(strrep(markdown, sprintf('\r\n'), lineBreak), sprintf('\r'), lineBreak);
    lines = regexp(markdown, '\n', 'split');
    number = 1;
    % Convert the text line by line.
    while number <= numel(lines)
        line = lines{number};
        number = number + 1;
        % Find whether the line is a fence.
        fence = strncmp(strtrim(line), fenceMark, numel(fenceMark));
        if state.inCode
            % Collect the lines of fenced code until the closing fence.
            if fence
                out{end + 1} = ['<pre><code>' escapeHtml(strjoin(state.code, lineBreak)) '</code></pre>']; %#ok<AGROW>
                state.inCode = false;
            else
                % Keep the line as code.
                state.code{end + 1} = line;
            end
            continue
        end
        if fence
            % Start fenced code.
            [out, state] = flushBlocks(out, state);
            state.inCode = true;
            state.code = {};
            continue
        end
        % Test for an empty line.
        if isempty(strtrim(line))
            % End the open blocks at an empty line.
            [out, state] = flushBlocks(out, state);
            continue
        end
        heading = regexp(line, '^(#+)\s+(.*?)\s*#*\s*$', 'tokens', 'once');
        if ~isempty(heading) && numel(heading{1}) <= P.report.headingLevels
            % Write a heading at the level given by the number of marks.
            [out, state] = flushBlocks(out, state);
            level = numel(heading{1});
            headingText = '';
            % Take the text where the heading has one.
            if numel(heading) > 1
                headingText = heading{2};
            end
            out{end + 1} = sprintf('<h%d>%s</h%d>', level, inlineHtml(headingText), level); %#ok<AGROW>
            continue
        end
        % Test for a rule.
        if ~isempty(regexp(line, rulePattern, 'once'))
            % Write a rule.
            [out, state] = flushBlocks(out, state);
            out{end + 1} = '<hr>'; %#ok<AGROW>
            continue
        end
        if line(1) == '>'
            % Collect a line of a block quote without its mark.
            if isempty(state.quote)
                [out, state] = flushBlocks(out, state);
            end
            state.quote{end + 1} = regexprep(line, '^>\s?', '');
            continue
        end
        % Test for a list item.
        item = regexp(line, itemPattern, 'match', 'once');
        if ~isempty(item)
            % End an open paragraph or block quote before a list item.
            if ~isempty(state.paragraph) || ~isempty(state.quote)
                [out, state] = flushBlocks(out, state);
            end
            % Find the depth and the kind of the list item.
            before = regexp(line, '^\s*', 'match', 'once');
            mark = regexp(strtrim(line), '^([-*+]|\d+[.)])', 'match', 'once');
            itemText = regexprep(line, '^\s*([-*+]|\d+[.)])\s+', '');
            % Count the spaces before the mark.
            indent = numel(strrep(before, sprintf('\t'), repmat(' ', 1, P.report.tabWidth)));
            depth = min(floor(indent / 2), numel(state.lists));
            tag = 'ol';
            % Test the kind of the mark.
            if any(mark(1) == '-*+')
                % Use a bullet list for the marks -, * and +.
                tag = 'ul';
            end
            [out, state] = closeLists(out, state, depth + 1);
            if numel(state.lists) == depth + 1 && ~strcmp(state.lists{end}, tag)
                % Replace a list of the other kind at the same depth.
                [out, state] = closeLists(out, state, depth);
            end
            if numel(state.lists) == depth + 1
                % End the item before this one in the same list.
                out = endItem(out);
            else
                % Open a list.
                out{end + 1} = ['<' tag '>']; %#ok<AGROW>
                state.lists{end + 1} = tag;
            end
            state.item = {itemText};
            continue
        end
        % Test for the heading line of a table.
        isTable = any(line == '|') && number <= numel(lines);
        if isTable && ~isempty(regexp(lines{number}, dividerPattern, 'once')) && any(lines{number} == '-')
            % Write a table from its heading line and the lines that follow the divider.
            [out, state] = flushBlocks(out, state);
            headCells = cellfun(@(c) ['<th>' inlineHtml(c) '</th>'], cellsOf(line), 'UniformOutput', false);
            out = [out {'<table>', ['<thead><tr>' headCells{:} '</tr></thead>'], '<tbody>'}]; %#ok<AGROW>
            % Skip the divider line.
            number = number + 1;
            while number <= numel(lines) && any(lines{number} == '|')
                % Write one row of the table.
                rowCells = cellfun(@(c) ['<td>' inlineHtml(c) '</td>'], cellsOf(lines{number}), 'UniformOutput', false);
                out{end + 1} = ['<tr>' rowCells{:} '</tr>']; %#ok<AGROW>
                number = number + 1;
            end
            % End the table.
            out = [out {'</tbody>', '</table>'}]; %#ok<AGROW>
            continue
        end
        if ~isempty(state.item)
            % Add a following line to the open list item.
            state.item{end + 1} = strtrim(line);
            continue
        end
        if ~isempty(state.quote) || ~isempty(state.lists)
            [out, state] = flushBlocks(out, state);
        end
        % Add the line to the open paragraph.
        state.paragraph{end + 1} = strtrim(line);
    end
    % Write fenced code that has no closing fence, then the open blocks.
    if state.inCode
        out{end + 1} = ['<pre><code>' escapeHtml(strjoin(state.code, lineBreak)) '</code></pre>'];
    end
    out = flushBlocks(out, state);
end

function title = titleOf(bodyLines, fallback)
%TITLEOF  Return the text of the first top-level heading.
%
% Inputs: bodyLines (cell row of char), HTML lines; fallback (char).
% Outputs: title (char), the heading without tags, still escaped for HTML,
%     or the escaped fallback where no line is a top-level heading.
% Equations: none.

    headingStart = '<h1>';
    first = find(strncmp(bodyLines, headingStart, numel(headingStart)), 1);
    title = escapeHtml(fallback);
    % Remove the tags from the heading.
    if ~isempty(first)
        title = regexprep(bodyLines{first}, '<[^>]*>', '');
    end
end
