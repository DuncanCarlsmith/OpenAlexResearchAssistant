function writeTextFile(path, text, prefix)
%WRITETEXTFILE  Write a text to a file in UTF-8.
%
% Inputs: path (char); text (char); prefix (double row), bytes written first.
% Outputs: none.
% Equations: none.

    % Open the file for writing in UTF-8 and stop if that fails.
    fid = fopen(path, 'w', 'n', 'UTF-8');
    if fid < 0
        error('OpenAlexResearchAssistant:file', 'Cannot write %s', path);
    end
    % Write the prefix bytes and then the text.
    fwrite(fid, prefix, 'uint8');
    fprintf(fid, '%s', text);
    fclose(fid);
end
