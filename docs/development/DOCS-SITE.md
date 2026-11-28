# Read-only documentation website

The website at [forged-sent.github.io/ForgedAndSentFitness](https://forged-sent.github.io/ForgedAndSentFitness/) is a generated view of `docs/` on `main`. Git remains the source of truth. Edit a source document through a pull request; there is no website editor. The maintainer must select **GitHub Actions** under repository **Settings → Pages** before deployment can work.

## Build and trust boundary

[The documentation workflow](../../.github/workflows/docs-site.yml) is separate from the required `ci-gate`. It checks out `main`, records that commit, and uses the same commit for collection, tests and building. Quartz is a separate checkout of `jackyzha0/quartz` **v4.5.2**, pinned to **4923affa7722dfc751f1074348e6dad214fe0c08**. It is never vendored. Configuration and site tooling live under [tooling/site](../../tooling/site/).

Quartz's `--directory` option reads a disposable copy of the docs. `HOME.md` becomes the root index; navigation leads with Needs your attention, Decisions, Architecture, Plan and Feature contracts. The Atlas is generated with the existing `build_explorer.py` and copied as one HTML file to `/atlas/`. Its source index includes repository code as part of that Atlas, not as separately published source files.

The collection job uses the GitHub CLI with only the workflow token. It lists open pull requests, their labels and check results on every build, failing if GitHub cannot be read. It does not run `live_status.py`: that script discovers and can update the maintainer's local checkout. Local branches and uncommitted edits cannot appear in the hosted view.

The workflow has no permissions by default. Only collection reads pull requests. Only deployment has `pages: write` and `id-token: write`. Dependencies and action references are pinned; no repository settings or secrets are configured by this build.

Pushes to `main`, a schedule every fifteen minutes, and manual runs on `main` build and deploy. Pull request events build a downloadable `docs-site-preview` artifact and never deploy. They use `pull_request_target` so the workflow, scripts and configuration come from `main`; no PR executable is checked out. Consequently the first version of this workflow cannot run before it is merged, and later PR changes to site tooling require local testing before merge. A preview artifact is a snapshot, not a live deployment.

## Workstation build

Use Python 3.11+, Git, Node 22+ and npm 10.9.2+, and the GitHub CLI authenticated for read access. From an isolated checkout:

```sh
git clone --branch v4.5.2 --depth 1 https://github.com/jackyzha0/quartz.git build/site-quartz
git -C build/site-quartz rev-parse HEAD
npm ci --prefix build/site-quartz --no-audit --no-fund
python3 tooling/site/collect.py --output build/docs-site/snapshot.json
python3 tooling/site/build.py --quartz build/site-quartz --snapshot build/docs-site/snapshot.json
python3 -m unittest discover -s tooling/site -p 'test_*.py' -v
```

The builder refuses a different Quartz commit. Output, input snapshots, page counts, broken-link reports and timings are under ignored `build/docs-site/`. No generated site or GitHub snapshot is committed. Quartz uses extensionless links; preview with a server that resolves `/name` to `/name.html`, not by opening HTML files directly. The URL prefix is `/ForgedAndSentFitness/`, matching the hosted project path.

## What is included and omitted

The site omits `docs/knowledge/archive/**`, the handoff template, hidden files including `.obsidian`, and files outside `docs/` except the single-file Atlas. References to excluded documents and repository source lead to GitHub instead. The site publishes Markdown and document assets; it does not serve arbitrary source scripts from the docs folder.

The work board and teaching board render as plain lists with headings. Resume's Dataview and Tasks blocks become a generated table of active handoff notes and a list of unchecked handoff steps. Unknown plugin queries fail the build instead of silently pretending they ran. Obsidian Base files remain downloadable definitions, not interactive Bases. Buttons or instructions in the original documentation may describe local Obsidian behavior; this site is read-only.

Every HTML page, including the Atlas and generated indexes, gets a `robots` **noindex, nofollow** tag. This requests exclusion from search engines; it does not restrict access. There is no analytics configuration. Type uses Saira Condensed and IBM Plex Sans and colors come from the [design system](../design/DESIGN-SYSTEM.md). Fonts are fetched at build time and served with the site.

## Turn it off

The maintainer can disable the Documentation site workflow to stop future builds, and unpublish the site in repository Settings → Pages to remove the existing deployment. Disabling the workflow alone leaves the last site available. No source documents need to be deleted. Removing the workflow and `tooling/site/` in a later pull request also leaves the Markdown usable in GitHub and Obsidian.

## Official references

- [Quartz v4.5.2 build flags](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/build.md)
- [Quartz v4.5.2 configuration](https://github.com/jackyzha0/quartz/blob/4923affa7722dfc751f1074348e6dad214fe0c08/docs/configuration.md)
- [GitHub Pages custom workflows](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages)

The Quartz documentation homepage now describes version 5; the links above match the pinned version 4 implementation.
