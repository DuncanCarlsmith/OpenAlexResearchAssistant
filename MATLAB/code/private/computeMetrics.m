function metrics = computeMetrics(records, isAuthorSearch, nowYear)
%COMPUTEMETRICS  Return the statistics of a set of records.
%
% Inputs: records (struct array); isAuthorSearch (logical), true for a
%     search by author name or ORCID; nowYear (double), the current year.
% Outputs: metrics (struct) with papers, citations, cites_per_paper,
%     cites_per_year (citations per year), scope ('author' or 'topic'), and
%     for an author search h_index and g_index.
% Equations: with the citation counts sorted as c1 >= c2 >= ... >= cn,
%     (1) h is the number of i with ci >= i;
%     (2) g is the largest i with c1 + ... + ci >= i^2;
%     (3) cites_per_year = citations / max(1, nowYear - firstYear + 1),
%         where firstYear is the earliest year above zero.

    % Start with no counts and no years.
    counts = [];
    years = [];
    if ~isempty(records)
        % Take the citation counts in falling order and the years.
        counts = sort([records.citations], 'descend');
        years = [records.year];
    end
    % Store the counts and the scope of the search.
    n = numel(counts);
    ranks = 1:n;
    metrics = struct('papers', n, 'citations', sum(counts), 'cites_per_paper', 0, ...
        'cites_per_year', 0, 'scope', 'topic');
    % Add the two indices for an author search.
    if isAuthorSearch
        metrics.scope = 'author';
        % Count the ranks whose count reaches the rank, equation (1).
        metrics.h_index = sum(counts >= ranks);
        % Find the last rank whose running total reaches the rank squared, equation (2).
        reached = find(cumsum(counts) >= ranks .* ranks, 1, 'last');
        metrics.g_index = sum(reached);
    end
    % Divide the citation total by the number of records.
    if n > 0
        metrics.cites_per_paper = metrics.citations / n;
    end
    % Divide by the span of years since the earliest record, equation (3).
    years = years(years > 0);
    if ~isempty(years)
        metrics.cites_per_year = metrics.citations / max(1, nowYear - min(years) + 1);
    end
end
