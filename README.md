# demo-app-1-repository

A small repository for trying out the agentic software factory.

## Purpose

This repository is a sandbox for the agentic software factory. It is used to
run tasks through the factory's stages, such as implementing and reviewing a
change, and to see the results. It does not hold a product or production
code, so changes here are experiments and can be made or discarded freely.

## Status

The repository is an experimental sandbox for the factory, and its content
may change or be discarded at any time.

## How a change reaches main

A change reaches `main` through a pull request, in these steps:

1. It is made on a separate branch. Branches that the factory creates are
   named `asf/<work-item-id>`, and their commits carry an `ASF-Work-Item`
   trailer with the same id.
2. A pull request is opened from that branch against `main`.
3. The `ci` workflow in `.github/workflows/ci.yml` runs on the pull request.
   If the repository variable `README_REQUIRED_HEADING` is set, it checks
   that `README.md` contains that heading as a line of its own, and it fails
   if not.
4. When the checks pass and the pull request is accepted, it is merged into
   `main` with a merge commit.

## Tests

The tests are the scripts in `src/test/sh/`, and each one is run with `bash`
from the repository root, for example `bash src/test/sh/average_test.sh`.

## Maintainer

This repository is maintained by the GitHub account
[@albertsanso](https://github.com/albertsanso), the owner of the repository
on GitHub. Questions about the repository or about changes to it go to
[@albertsanso](https://github.com/albertsanso).

## License

This repository is licensed under the MIT License.
