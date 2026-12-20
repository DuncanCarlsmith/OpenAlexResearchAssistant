function stamp = utcStamp()
%UTCSTAMP  Return the current UTC time as yyyy-mm-ddTHH:MM:SSZ.
%
% Inputs: none.
% Outputs: stamp (char).
% Equations: none.

    if exist('OCTAVE_VERSION', 'builtin') > 0
        % Format the UTC time with the Octave time functions.
        stamp = strftime('%Y-%m-%dT%H:%M:%SZ', gmtime(time()));
    else
        % Format the UTC time with the MATLAB datetime class.
        stamp = char(datetime('now', 'TimeZone', 'UTC', 'Format', 'yyyy-MM-dd''T''HH:mm:ss''Z'''));
    end
end
