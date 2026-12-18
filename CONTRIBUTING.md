# Contributing to knownAt

Thanks for helping make point-in-time feature engineering trustworthy.
Contributions of every size are welcome: bug reports, examples,
vignettes, tests and new feature specifications.

## Getting started

1.  Fork the repository and clone your fork.
2.  Open the project in RStudio, or from R:

``` r

install.packages(c("devtools", "roxygen2", "testthat"))
devtools::load_all()
devtools::test()
```

3.  Pick an open issue, ideally one labelled [good first
    issue](https://github.com/umeshtharukaofficial/knownAt/labels/good%20first%20issue).
    Comment on it so others know you are working on it.

## Making a change

- One focused change per pull request, branched from `main`.
- Add or update tests in `tests/testthat/` for any behaviour change.
- Documentation is written with roxygen2 comments above each function.
  Run `roxygen2::roxygenise()` after changing them and commit the
  regenerated `man/` pages.
- Add a bullet to `NEWS.md` under the development version heading.
- Run the full check before opening the pull request:

``` r

devtools::test()
devtools::check()
```

## Research claims

knownAt is backed by a published study ([DOI
10.5281/zenodo.24012991](https://doi.org/10.5281/zenodo.24012991)).
Numbers quoted in documentation must match the paper’s measured results.
If you add a benchmark, report only numbers you actually measured, with
the code to reproduce them.

## Questions

Use
[Discussions](https://github.com/umeshtharukaofficial/knownAt/discussions)
for questions and ideas, and issues for bugs and concrete feature
requests.

## Running Python tests

From a clean checkout, create a virtual environment and install the
Python package in editable mode with its development dependencies:

``` R
cd python
python3 -m venv .venv
source .venv/bin/activate  # Windows: .venv\Scripts\activate
python -m pip install -e '.[dev]'
python -m pytest -q
```

The `dev` extra includes pytest and the optional DuckDB and Polars
backends used by the test suite.
