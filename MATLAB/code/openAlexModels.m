function models = openAlexModels()
%OPENALEXMODELS  Return the list of model names kept in shared/models.csv.
%
% Purpose: Give a user a list of model names to choose from, which the user
%     extends with a text editor when a provider changes its models. The
%     list is for display. The functions of the package accept any model
%     name and do not test a name against the list. Requested by Duncan
%     Carlsmith on 20 December 2026.
% Inputs: none.
% Outputs: models, a 1-by-N struct array with the char fields provider
%     (anthropic or openai), model (the name as the provider writes it) and
%     note.
% Equations: none.
% Simplifications: a name in the list is not tested with the provider, so a
%     listed model can be withdrawn or unavailable to the key of a user. A
%     note holds no comma.
% Random draw order: no random numbers are used.
% Input checks: none.
% Covering tests: tests/testKeys.m.

    % Read every row of the shared file as text.
    models = readSharedCsv('models.csv');
end
