function digest = sha256Hex(text)
%SHA256HEX  Return the SHA-256 digest of a text in hexadecimal.
%
% Inputs: text (char).
% Outputs: digest (char), 64 lower-case hexadecimal digits of the digest of
%     the text in UTF-8.
% Equations: none.

    bytes = unicode2native(text, 'UTF-8');
    if exist('OCTAVE_VERSION', 'builtin') > 0
        % Compute the digest with the Octave function hash.
        digest = hash('sha256', char(bytes));
    else
        % Compute the digest with the Java class MessageDigest.
        engine = java.security.MessageDigest.getInstance('SHA-256');
        engine.update(typecast(uint8(bytes), 'int8'));
        raw = typecast(engine.digest(), 'uint8');
        % Write each byte as two hexadecimal digits.
        digest = lower(reshape(dec2hex(raw, 2)', 1, []));
    end
end
