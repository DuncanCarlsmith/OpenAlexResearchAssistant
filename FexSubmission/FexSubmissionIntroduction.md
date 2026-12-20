# OpenAlex Research Assistant

Search OpenAlex, screen the works with an AI model, and write an HTML and Markdown summary with clickable references.

Author: D. Carlsmith

![Three parts of a summary page: the top of the page, body sections with citation links, and the reference list with links to the works](../docs/summary_page_example.png)

## Introduction

A literature search in a new field often starts with a few words and returns hundreds or thousands of works. [OpenAlex](https://en.wikipedia.org/wiki/OpenAlex) is a free and open index of scholarly works, authors, and venues [[1]](https://arxiv.org/abs/2205.01833). A [large language model](https://en.wikipedia.org/wiki/Large_language_model) can read the titles and the abstracts of several works in one request. OpenAlexResearchAssistant holds two parallel packages, one in MATLAB and one in Python, with the same functions, and a file `README.md` on its folders and files. The functions search OpenAlex, send the works to a model chosen by the user, and write a summary of the search results as an [HTML](https://en.wikipedia.org/wiki/HTML) page and as a [Markdown](https://en.wikipedia.org/wiki/Markdown) file. The model is instructed to cite a work after each statement of the summary. Each citation is a link to a reference with a link to the work, so the user can browse the works and judge them.

This script explores the MATLAB package with a worked example on [Chladni figures](https://en.wikipedia.org/wiki/Ernst_Chladni#Chladni_figures), the patterns that sand forms on a vibrating plate. With the default settings, the script performs no search. It reads the works of a saved search and the saved replies of the model. A reader without accounts can therefore run it. If the reader sets the 'Try this' item `runLive` to true, the functions send a new search to OpenAlex and new requests to a model. The reader sets the search text, the topic, and the model, and needs an account with the company that runs the model, as described in the Background. The script writes its files with the date and time in their names, so the files of earlier runs are kept.

The terms are defined and the steps are described in the Background. In Part I, the script obtains the works of the search. In Part II, the model scores the works. In Part III, the model extracts the content of the abstracts. In Part IV, the model writes the summary, and a function of the package writes the HTML page. The parameters are in Appendix A, the folders and files in Appendix B, and the local functions in Appendix C.

The settings that a reader can change are marked 'Try this'. Further explorations are in the 'Challenges' at the end. Definitions of terms are behind the hyperlinks, and references are at the end. Other Live Scripts by the author are listed at the [MATLAB File Exchange](https://www.mathworks.com/matlabcentral/fileexchange/?q=carlsmith&sort=date_desc_submitted).

## Reference

1) Priem, J., Piwowar, H., and Orr, R. (2022). OpenAlex: A fully-open index of scholarly works, authors, venues, institutions, and concepts. [https://arxiv.org/abs/2205.01833](https://arxiv.org/abs/2205.01833)
