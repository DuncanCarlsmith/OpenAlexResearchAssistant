function results = testReport()
%TESTREPORT  Tests of openAlexReport.
%
% Kind: verification. The HTML pages are compared with the pages that Python
% wrote, in verification/S3_reference. The Python file tests/test_report.py
% has the same tests.
%
% Outputs: results, a struct array with the fields name (char), passed
%     (logical) and message (char), one element per test.

    tests = {
        'sample agrees with the reference', @sampleAgrees
        'synthesis agrees with the reference', @synthesisAgrees
        'text is escaped and unsafe links are dropped', @textIsEscaped
        'title and output', @titleAndOutput
        'missing file', @missingFile};
    results = struct('name', {}, 'passed', {}, 'message', {});
    for k = 1:size(tests, 1)
        results(end+1) = runOne(tests{k, 1}, tests{k, 2}); %#ok<AGROW>
    end
end

function r = runOne(name, test)
% Run one test function and record whether it raised an error.
    r = struct('name', name, 'passed', true, 'message', '');
    try
        test();
    catch err
        r.passed = false;
        r.message = err.message;
    end
end

function folder = projectFolder()
% Return the project folder, two levels above this file.
    folder = fileparts(fileparts(fileparts(mfilename('fullpath'))));
end

function file = sampleSource()
% Return the path of the sample fixture.
    file = fullfile(projectFolder(), 'shared', 'test_fixtures', 'report_sample.txt');
end

function file = synthesisSource()
% Return the path of the reference synthesis.
    file = fullfile(projectFolder(), 'verification', 'S2_reference', 'synthesize.md');
end

function text = reference(name)
% Return the text of one reference page.
    text = fileread(fullfile(projectFolder(), 'verification', 'S3_reference', name));
end

function file = copyInput(source, name)
% Copy a Markdown source into a new temporary folder under a new name and return the path.
    folder = tempname();
    mkdir(folder);
    file = fullfile(folder, name);
    copyfile(source, file);
end

function [out, text] = htmlOf(source, name, varargin)
% Convert a copy of a source and return the output and the page.
    out = openAlexReport(copyInput(source, name), 'Verbose', false, varargin{:});
    text = fileread(out.html);
end

function sampleAgrees()
% Test: sample agrees with the reference.
    [out, text] = htmlOf(sampleSource(), 'report_sample.md');
    assert(~isempty(regexp(out.html, 'report_sample\.html$', 'once')), 'name of the page');
    assert(isequal(fieldnames(out), {'html'}), 'fields of the output');
    assert(strcmp(text, reference('report_sample.html')), 'page differs from the reference');
end

function synthesisAgrees()
% Test: synthesis agrees with the reference.
    [~, text] = htmlOf(synthesisSource(), 'synthesize.md');
    assert(strcmp(text, reference('synthesize.html')), 'page differs from the reference');
    assert(~isempty(strfind(text, '<a href="#ref-1">')), 'citation link'); %#ok<STREMP>
    assert(~isempty(strfind(text, '<li><a id="ref-1"></a>')), 'reference anchor'); %#ok<STREMP>
end

function textIsEscaped()
% Test: text is escaped and unsafe links are dropped.
    [~, text] = htmlOf(sampleSource(), 'report_sample.md');
    assert(~isempty(strfind(text, 'a raw &lt;b&gt;tag&lt;/b&gt;')), 'raw tag is escaped'); %#ok<STREMP>
    assert(isempty(strfind(text, 'javascript:')), 'script link is dropped'); %#ok<STREMP>
    assert(isempty(strfind(text, 'other.html')), 'relative link is dropped'); %#ok<STREMP>
    assert(~isempty(strfind(text, '<a href="https://example.org/d%20e">d</a>')), 'space in a target'); %#ok<STREMP>
end

function titleAndOutput()
% Test: title and output.
    base = fullfile(tempname(), 'named');
    mkdir(fileparts(base));
    [out, text] = htmlOf(sampleSource(), 'a.md', 'Title', 'A <title>', 'Output', base);
    assert(strcmp(out.html, [base '.html']), 'output path');
    assert(~isempty(strfind(text, '<title>A &lt;title&gt;</title>')), 'title of the caller'); %#ok<STREMP>
    [~, text] = htmlOf(sampleSource(), 'b.md');
    assert(~isempty(strfind(text, '<title>Sample report &amp; &lt;tags&gt;</title>')), 'title from the heading'); %#ok<STREMP>
    plain = fullfile(tempname(), 'plain name.md');
    mkdir(fileparts(plain));
    fid = fopen(plain, 'w');
    fprintf(fid, 'No heading here.\n');
    fclose(fid);
    out = openAlexReport(plain, 'Verbose', false);
    assert(~isempty(strfind(fileread(out.html), '<title>plain name</title>')), 'title from the file name'); %#ok<STREMP>
end

function missingFile()
% Test: missing file.
    try
        openAlexReport(fullfile(tempname(), 'none.md'), 'Verbose', false);
    catch err
        assert(strncmp(err.message, 'Markdown file not found: ', numel('Markdown file not found: ')), err.message);
        return
    end
    error('The report did not stop with an error.');
end
