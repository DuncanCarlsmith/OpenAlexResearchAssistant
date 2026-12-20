function value = parseParameterValue(text, rule)
%PARSEPARAMETERVALUE  Convert the text of a default into a value.
%
% Inputs: text (char), the default column of one row; rule (char), the rule
%     column of the same row.
% Outputs: value, [] for an empty text; a double scalar for a range rule; a
%     double row vector for a list rule; the char text for an options or any
%     rule.
% Equations: none.

    % Take the first word of the rule as its kind.
    kind = strtok(rule);
    if any(strcmp(kind, {'options', 'any'}))
        % Return the text unchanged for a rule that holds text.
        value = text;
    else
        % Convert the words to numbers; an empty text gives [].
        value = sscanf(text, '%f')';
    end
end
