"""metrics: statistics of a set of records.

The MATLAB file MATLAB/code/private/computeMetrics.m has the same steps.
"""


def computeMetrics(records, isAuthorSearch, nowYear):
    """computeMetrics: return the statistics of a set of records.

    Purpose: Summarize the retrieved set by its record count and citation
        counts. The h and g indices are reported for an author search only,
        because for a topic search sorted by citations they repeat the size
        of the set. Defined in Section 6 of the design proposal.
    Inputs: records (list of dict); isAuthorSearch (bool), true for a search
        by author name or ORCID; nowYear (int), the current year.
    Outputs: dict with papers (int), citations (int), cites_per_paper
        (float), cites_per_year (float, citations per year), scope ("author"
        or "topic"), and for an author search h_index and g_index (int).
    Equations: with the citation counts sorted as c1 >= c2 >= ... >= cn,
        (1) h is the number of i with ci >= i;
        (2) g is the largest i with c1 + ... + ci >= i^2;
        (3) cites_per_year = citations / max(1, nowYear - firstYear + 1),
            where firstYear is the earliest year above zero.
    Simplifications: the statistics describe the retrieved records, not the
        whole record of an author.
    Random draw order: no random numbers are used.
    Input checks: none.
    Covering tests: tests/test_search.py.
    """
    # Sort the citation counts from largest to smallest.
    counts = sorted((r["citations"] for r in records), reverse=True)
    n = len(counts)
    metrics = {"papers": n, "citations": sum(counts), "cites_per_paper": float(0),
               "cites_per_year": float(0), "scope": "author" if isAuthorSearch else "topic"}
    # Add the two indices for an author search.
    if isAuthorSearch:
        # Count the ranks whose count reaches the rank, equation (1).
        metrics["h_index"] = sum(1 for i in range(n) if counts[i] >= i + 1)
        # Find the last rank whose running total reaches the rank squared, equation (2).
        totals = [sum(counts[:i + 1]) for i in range(n)]
        reached = [i + 1 for i in range(n) if totals[i] >= (i + 1) * (i + 1)]
        metrics["g_index"] = reached[-1] if reached else 0
    # Divide the citation total by the number of records.
    if n > 0:
        metrics["cites_per_paper"] = metrics["citations"] / n
    # Divide by the span of years since the earliest record, equation (3).
    years = [r["year"] for r in records if r["year"] > 0]
    if years:
        metrics["cites_per_year"] = metrics["citations"] / max(1, nowYear - min(years) + 1)
    return metrics
