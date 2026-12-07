# Data platforms

This folder is for evaluating the performance of different data platforms, on both sides of the stack:

- **Compute:** the engines that run the queries and transformations.
- **Storage:** where the data lives and in what format (table formats, catalogs, object stores).

It is for a first evaluation only: the source is read, built and tried locally here, and the projects with strong fundamentals are evaluated further elsewhere.

## Open source projects

Each open source project under evaluation is cloned into `code/<name>`. That folder is gitignored: it holds upstream source only, and can be deleted and rebuilt at any time.

[`repos.txt`](repos.txt) is the committed record of what is evaluated: one line per project with its name, clone URL, the ref (tag, branch or commit) being evaluated, and whether it is about compute, storage or both. Pin a tag or commit when you test something, so results point at a known version.

```sh
npm run platforms:clone              # clone or update every project in repos.txt
npm run platforms:clone -- duckdb    # only the ones named
```

The script makes partial clones (`--filter=blob:none`): full history, with file contents fetched only when they are checked out, so even large repos stay quick to clone.

To add a project, add a line to `repos.txt` and run the script. To drop one, remove its line and delete `code/<name>`.
