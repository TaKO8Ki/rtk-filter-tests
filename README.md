# RTK filter tests

Ecosystem-level regression tests for [RTK](https://github.com/rtk-ai/rtk)
filters. A catalog associates pinned open-source repositories with filters;
shell case files define how each repository is exercised.

The initial suite targets the SBT filter in
[rtk-ai/rtk#752](https://github.com/rtk-ai/rtk/pull/752) using pinned Scala and
Typelevel repositories.

## Design

[`catalog.yaml`](catalog.yaml) contains only repository metadata and filter
associations:

```yaml
repositories:
  typelevel-cats:
    url: https://github.com/typelevel/cats.git
    revision: 75888eca239fd22f1a53666b80e206a0da021ac5
    filters:
      - sbt
```

Commands and assertions remain ordinary shell code in a conventional path:

```text
cases/typelevel-cats/sbt.sh
```

The generic runner selects catalog entries for a filter, checks out each pinned
revision, and delegates execution to that filter. The shared comparison helper
runs the project command natively and through RTK, then compares exit status and
output size. Filter-specific validators inspect the filtered output.

The current SBT corpus covers these real commands:

| Repository | Commands | Purpose |
| --- | --- | --- |
| `typelevel/cats` | `kernelJVM/compile`, `kernelLawsJVM/test` | Scoped compile and 1,701-test MUnit run |
| `scala/scala3-example-project` | `run` | Deterministic root application run |
| `typelevel/cats-effect` | `exampleJVM/run` | Scoped long-running application, terminated after 30 seconds |

The Cats Effect example prints `started` and then intentionally runs forever.
The case precompiles both worktrees, applies the same timeout to native SBT and
RTK, and verifies that both outputs preserve the startup marker.

```text
catalog.yaml                         Repository/filter associations
cases/typelevel-cats/sbt.sh          Project-specific commands
filters/sbt/run-project.sh           SBT container and project execution
filters/sbt/validate.sh              SBT output assertions
filters/sbt/command-contract.sh      Fast process-behavior probes
lib/compare.sh                       Native-versus-RTK comparison
runners/                             Generic entry points
```

## Local usage

Prerequisites are Linux, Ruby, Docker, and a candidate RTK binary. Build PR
#752 without creating a local branch:

```bash
git clone https://github.com/rtk-ai/rtk.git rtk-pr-752
cd rtk-pr-752
git fetch origin refs/pull/752/head
git switch --detach FETCH_HEAD
cargo build
```

Run the complete SBT suite:

```bash
RTK_BIN=/absolute/path/to/rtk ./runners/run.sh sbt
```

Run only the fast command-contract checks, which require no Java or Docker:

```bash
RTK_BIN=/absolute/path/to/rtk ./runners/run-contract.sh sbt
```

Run only cataloged SBT projects:

```bash
RTK_BIN=/absolute/path/to/rtk ./runners/run-projects.sh sbt
```

Results are written beneath `.results/<filter>/<repository>/`. Checkouts and
other generated state live beneath `.work/`; both are ignored.

## GitHub Actions

For the initial review, `Filter candidate` runs on pushes to any branch except
`main`. Push-triggered runs use the `sbt` filter and
`refs/pull/752/head`. The workflow also supports manual runs that accept a filter
and an RTK branch, tag, commit, or pull-request ref.

Open **Actions → Filter candidate → Run workflow**. The candidate is built once
and reused by the command-contract and real-project jobs. Real-project reports
are uploaded even when an assertion fails. A final report job consolidates the
candidate revision, job outcomes, command-contract output, and per-project
summaries into `review-report.md`. The report is shown in the workflow summary
and uploaded with the native and filtered logs for use during code review. If
the tested commit belongs to an open pull request, the report job also creates
or updates a single pull-request comment with the exact commands, collapsible
native and RTK-filtered output previews, and a workflow link. Complete logs
remain available in the report artifact.

## Adding a repository

1. Add its URL, pinned commit, and targeted filters to `catalog.yaml`.
2. Add `cases/<repository-id>/<filter>.sh` using helpers from `lib/compare.sh`
   and the filter validator.
3. Run `scripts/catalog.rb <filter>` to validate selection.
4. Run `bash -n` on the new case script, then execute the targeted filter suite.
