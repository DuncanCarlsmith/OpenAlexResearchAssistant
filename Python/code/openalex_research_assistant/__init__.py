"""OpenAlexResearchAssistant: search OpenAlex and digest the records with an AI model.

Not affiliated with OpenAlex. The MATLAB package in the MATLAB folder has the
same function names and reads the same shared parameter table.
"""
from .analyze import openAlexAnalyze
from .export import exportRecords, formatReference
from .keys import findKey, openAlexKeyStatus, openAlexModels
from .metrics import computeMetrics
from .parameters import defaultParameters, parameterTable, validateParameters
from .records import recordsFromPage
from .report import openAlexReport
from .search import OpenAlexError, openAlexSearch

__all__ = ["OpenAlexError", "computeMetrics", "defaultParameters", "exportRecords", "findKey",
           "formatReference", "openAlexAnalyze", "openAlexKeyStatus", "openAlexModels", "openAlexReport", "openAlexSearch", "parameterTable", "recordsFromPage", "validateParameters"]
