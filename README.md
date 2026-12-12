# Fortran formatter comparison

This repository compares Fortran formatters and formatting rules on the TEMPO
microphysics sources (free-form Fortran, `.F90`). The `codee-*` and
`fprettify-*` directories hold the same 15 files as `original`, each formatted
with a different tool or rule set. `fortitude-cam-sima` holds no sources: it
lints `original` and the formatted directories with the CAM-SIMA rules.

| Directory | Contents |
|-----------|----------|
| [`original`](original) | Unformatted sources, as they were |
| [`codee-ccpp-framework`](codee-ccpp-framework) | Formatted with the free **Codee formatter**, using the [`.codee-format`](codee-ccpp-framework/.codee-format) rules from [NCAR/ccpp-framework](https://github.com/NCAR/ccpp-framework) |
| [`codee-neptune`](codee-neptune) | Formatted with the Codee formatter, using the [`.codee-format`](codee-neptune/.codee-format) rules from the U.S. Navy's NEPTUNE model |
| [`fprettify-ccpp-framework`](fprettify-ccpp-framework) | Formatted with [**fprettify**](https://github.com/fortran-lang/fprettify), using [`.fprettify.rc`](fprettify-ccpp-framework/.fprettify.rc) settings that come as close to the ccpp-framework Codee rules as fprettify's options allow |
| [`fortitude-cam-sima`](fortitude-cam-sima) | The [**fortitude**](https://github.com/PlasmaFAIR/fortitude) linter configuration from [ESCOMP/CAM-SIMA](https://github.com/ESCOMP/CAM-SIMA) (`fortitude-errors.toml`, `fortitude.toml`) and one lint log per directory (`<directory>.log`) |
| [`codee-bug-reports`](codee-bug-reports) | Codee formatter bugs found along the way, with minimal test cases (see its own [README](codee-bug-reports/README.md)) |
| `bin` | The installed formatters and linter. Not committed (listed in `.gitignore`). |

Each formatted directory also contains its configuration file and the log of the
last formatter run (`log.codee` or `log.fprettify`).

**All commands in this README start in the top-level directory of the
repository.** Commands that have to run inside a formatted directory, so that the
formatter finds its configuration file there, run in a subshell `( cd ... )`.
When a block finishes, you are back in the top-level directory.

## 1. Install the tools

All tools go into `./bin`, which is not committed.

### Codee

Codee ships as a self-contained tarball.

```bash
# in the top-level directory
CODEE_VERSION=2026.1.2          # latest release when this was written; see https://docs.codee.com/changelog
mkdir -p bin
curl -L -o bin/codee-${CODEE_VERSION}-linux-x86_64.tar.gz \
  https://codee.com/release/codee-${CODEE_VERSION}-linux-x86_64.tar.gz
tar -xzf bin/codee-${CODEE_VERSION}-linux-x86_64.tar.gz -C bin
export PATH="${PWD}/bin/codee-${CODEE_VERSION}-linux-x86_64/bin:${PATH}"
```

For Linux on ARM, use `linux-aarch64` in place of `linux-x86_64`. The `export`
uses `${PWD}`, so run it in the top-level directory. Repeat it in every new
shell.

The first time you run `codee`, it asks you to accept the formatter EULA
(`EULA_Formatter.txt` in the extracted directory) by typing `Yes`. Do this once,
interactively:

```bash
codee --version
```

For non-interactive use (e.g. CI), `codee` also accepts `--accept-eula`. The
formatter needs no license file.

### fprettify

Use the GitHub `master` branch, pinned to commit
[`efac952`](https://github.com/fortran-lang/fprettify/commit/efac9526e10b8755560fe0b1f119b641ddcac805)
(2026-08-02). The latest PyPI release, 0.3.7, dates from 2020. It lacks
`--whitespace-concat` (Codee `Concat: Both`), which `.fprettify.rc` uses, and it
never splits long lines. Both print `0.3.7` for `fprettify --version`.
`pip show fprettify` reports the GitHub build as `0.3.8.dev101+gefac9526e`.

Install it into a Python virtual environment. You need Python ≥ 3.8 with the
`venv` module, and `git`.

```bash
# in the top-level directory
python3 -m venv bin/fprettify-venv
source bin/fprettify-venv/bin/activate
pip install "git+https://github.com/fortran-lang/fprettify.git@efac9526e10b8755560fe0b1f119b641ddcac805"
fprettify --help | grep whitespace-concat      # must be listed
```

To leave the environment, run `deactivate`. To use it again in a new shell, run
`source bin/fprettify-venv/bin/activate` in the top-level directory.

If the system Python is too old or has no `venv`, you can use Miniconda instead:

```bash
# in the top-level directory
mkdir -p bin
curl -L -o bin/miniconda.sh https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
bash bin/miniconda.sh -b -p "${PWD}/bin/miniconda3"
source bin/miniconda3/bin/activate
pip install "git+https://github.com/fortran-lang/fprettify.git@efac9526e10b8755560fe0b1f119b641ddcac805"
```

### fortitude

fortitude is a Fortran linter written in Rust and distributed on PyPI as
`fortitude-lint`. CAM-SIMA's CI installs `fortitude-lint==0.9.*`, so this
repository uses 0.9.2, the newest 0.9 release. (The newest release overall is
0.10.1.) It gets its own virtual environment:

```bash
# in the top-level directory
python3 -m venv bin/fortitude-venv
source bin/fortitude-venv/bin/activate
pip install "fortitude-lint==0.9.2"
fortitude --version                            # fortitude 0.9.2
```

`fortitude-cam-sima/fortitude.toml` and `fortitude-cam-sima/fortitude-errors.toml`
are unchanged copies of `test/fortitude.toml` and `test/fortitude-errors.toml`
from CAM-SIMA's `development` branch at commit
[`e485a7f`](https://github.com/ESCOMP/CAM-SIMA/tree/e485a7f30ed9f2a212d351edc3ea0fbad091b886/test).
To fetch them again:

```bash
# in the top-level directory
for f in fortitude.toml fortitude-errors.toml; do
  curl -L -o "fortitude-cam-sima/${f}" \
    "https://raw.githubusercontent.com/ESCOMP/CAM-SIMA/e485a7f30ed9f2a212d351edc3ea0fbad091b886/test/${f}"
done
```

## 2. Reproduce the formatted directories

Each step copies the unformatted sources from `original` over the files in a
formatted directory, then runs the formatter **inside** that directory. The
formatter formats the files in place. It finds the configuration file because
both tools look for it in the directory of each input file and the directories
above it.

Neither formatter produces a stable result in one pass (see
[Worth knowing](#5-worth-knowing)). Both steps therefore run the formatter
repeatedly until a pass changes nothing. The log file keeps the output of that
last pass.

### Codee (both rule sets)

Codee prints a summary line after each run, and the loop stops when it reports
`0 formatted files`.

```bash
# in the top-level directory, with codee on PATH (step 1)
for dir in codee-ccpp-framework codee-neptune; do
  cp -r original/. "${dir}/"
  (
    cd "${dir}"
    for pass in $(seq 1 10); do
      codee format --verbose . > log.codee 2>&1
      echo "${dir} pass ${pass}: $(tail -n 1 log.codee | sed 's/.*info: //')"
      grep -q ' 0 formatted files' log.codee && break
    done
  )
done
git status --short codee-ccpp-framework codee-neptune
```

With Codee 2026.1.2, each directory needs three passes:

```
codee-ccpp-framework pass 1: 15 parsed files, 13 formatted files, 10093 detected formatting issues (10094 fixed) in ...
codee-ccpp-framework pass 2: 15 parsed files, 10 formatted files, 502 detected formatting issues (502 fixed) in ...
codee-ccpp-framework pass 3: 15 parsed files, 0 formatted files, 0 detected formatting issues (0 fixed) in ...
```

If `git status` lists nothing but the two `log.codee` files, the run reproduced
the committed sources. `log.codee` differs from run to run: Codee formats files
in parallel, so the order of the messages changes, and the log contains absolute
paths and timings.

### fprettify

fprettify prints no summary, so the loop compares checksums of the sources
before and after each pass.

```bash
# in the top-level directory, with the fprettify environment activated (step 1)
cp -r original/. fprettify-ccpp-framework/
(
  cd fprettify-ccpp-framework
  for pass in $(seq 1 10); do
    before=$(find . -name '*.F90' -exec md5sum {} + | sort | md5sum)
    fprettify -r . > log.fprettify 2>&1
    after=$(find . -name '*.F90' -exec md5sum {} + | sort | md5sum)
    echo "fprettify pass ${pass}: $([ "${before}" = "${after}" ] && echo 'no changes' || echo 'files changed')"
    [ "${before}" = "${after}" ] && break
  done
)
git status --short fprettify-ccpp-framework
```

Three passes are needed: pass 1 changes all 15 files, pass 2 changes one more
file, and pass 3 changes nothing. If `git status` lists nothing, the run
reproduced the committed files.

fprettify also reads `~/.fprettify.rc` if one exists. Move it out of the way
first, or the results may differ.

### fortitude (lint all directories)

Run this after the formatter steps. It lints `original` and the three formatted
directories with both CAM-SIMA configurations, and writes one log per directory
to `fortitude-cam-sima/<directory>.log`. Each log has the per-rule statistics
followed by the full list of violations, first for `fortitude-errors.toml`, then
for `fortitude.toml`. No `cd` is needed: the configuration files are passed with
`--config-file`. fortitude returns an error status when it finds violations;
`|| true` keeps that from stopping a shell that runs with `set -e`.

```bash
# in the top-level directory, with the fortitude environment activated (step 1)
for dir in original codee-ccpp-framework codee-neptune fprettify-ccpp-framework; do
  log="fortitude-cam-sima/${dir}.log"
  {
    for cfg in fortitude-errors fortitude; do
      echo "=== ${cfg}.toml: statistics ==="
      fortitude --config-file "fortitude-cam-sima/${cfg}.toml" check --output-format concise --statistics "${dir}" || true
      echo
      echo "=== ${cfg}.toml: violations ==="
      fortitude --config-file "fortitude-cam-sima/${cfg}.toml" check "${dir}" || true
      echo
    done
  } 2>&1 | sed "s|${PWD}/||g" > "${log}"
  echo "${dir}: $(grep 'Number of errors' "${log}" | sed -n 1p | sed 's/.*: //') errors, $(grep 'Number of errors' "${log}" | sed -n 3p | sed 's/.*: //') warnings"
done
git status --short fortitude-cam-sima
```

Expected output:

```
original: 494 errors, 2276 warnings
codee-ccpp-framework: 444 errors, 1283 warnings
codee-neptune: 444 errors, 1283 warnings
fprettify-ccpp-framework: 451 errors, 1143 warnings
```

fortitude calls every violation an "error" in its summary line. "Errors" and
"warnings" here mean the violations of `fortitude-errors.toml` and
`fortitude.toml`, as in CAM-SIMA's CI. The logs have the same content on every
run, but fortitude works in parallel, so the order of some lines can change: the
syntax-error warnings, and violations reported at the same position.

## 3. The formatting rules

Style option references:
[Codee](https://docs.codee.com/formatter/style-options),
[fprettify](https://github.com/fortran-lang/fprettify#usage) (or `fprettify --help`).

### Codee: ccpp-framework vs NEPTUNE

The two `.codee-format` files are the same except for two settings under
`SpacesAroundOperators`:

| Option | ccpp-framework | NEPTUNE | Effect |
|--------|----------------|---------|--------|
| `LogicalNot` | `Trailing` | `NoTrailing` | `.not. x` becomes `.not.x` |
| `CommaInArrayDeclDimensions` | (not set) | `OnlyTrailing` | sets comma spacing in declarations such as `dimension(:, :)` explicitly; no visible effect on these files |

The only difference between the sources in `codee-ccpp-framework` and
`codee-neptune` comes from `LogicalNot`.

### fprettify: how the ccpp-framework Codee options map to fprettify

The left column refers to [`codee-ccpp-framework/.codee-format`](codee-ccpp-framework/.codee-format),
the middle column to [`fprettify-ccpp-framework/.fprettify.rc`](fprettify-ccpp-framework/.fprettify.rc).

✅ matched, ⚠️ partly matched, ❌ fprettify has no option for it

| Codee option | fprettify option | |
|---|---|---|
| `IndentSize: 2` | `indent=2` | ✅ |
| `IndentExceptions: Comments: Indent` | (built in) | ⚠️ fprettify indents comments, but leaves a comment that starts in column 1 in column 1. This is hard-coded. The `!!`/`!>` Doxygen headers before procedures therefore stay at column 1. |
| `IndentExceptions: Contains: IndentBeforeAndAfter` | (built in) | ✅ `contains` at module level, procedures indented |
| `ContinuationIndentSize: DoubleIndentSize` | — | ❌ fprettify aligns continuation lines with the opening parenthesis or `::` of the first line. Codee indents them by 2 × `IndentSize`. |
| `ColumnLimit: 120` | `line-length=120` | ⚠️ When a statement would exceed the limit, fprettify first moves an inline comment to a line of its own. If the statement is still too long, it splits it at the last space or comma that fits and adds `&`. It cannot split comment lines or lines without a usable break point, such as long string literals. Those stay over the limit: fprettify does not reformat them and writes a warning to `log.fprettify`. (Splitting is new in GitHub master. Release 0.3.7 never splits.) |
| `BreakBeforeBinaryOperators: true` | — | ❌ fprettify splits at the last space or comma that fits, without regard to operators. This can leave splits such as `real(spechum(i, j, &` / `k), kind=kind_phys)`. |
| `AlignUseItems: OneItemPerLine` | — | ❌ `use ..., only:` lists stay on one line |
| `AlignAssignmentOperators: true` | — | ❌ fprettify does not align anything |
| `Casing: Keywords / LogicalConstants / LogicalOperators / RelationalOperators: Lowercase` | `case=[1,1,1,1]` | ✅ keywords, intrinsic procedures/modules, operators and constants lowercased |
| `Casing: Identifiers: Lowercase` | — | ❌ fprettify changes case only for intrinsics, so `niCCN3` stays `niCCN3`. It does lowercase intrinsic functions such as `ALOG`. |
| `RelationalOperators: UseSymbols` | `enable-replacements=true`, `c-relations=true` | ✅ `.lt.` → `<`, etc. |
| `SpacesAroundOperators: Assignment / Association / ControlFlowAssignment: Both` | `whitespace-assignment=true` | ⚠️ Codee also puts spaces around some `=` in I/O control lists, as in `write(errmsg, fmt = '...')`. That is a Codee bug (see [`codee-bug-reports`](codee-bug-reports/README.md), problem 4). fprettify does not. |
| `SpacesAroundOperators: KeywordAssignment / ParameterAssignment: NoSpaces` | (default) | ✅ `kind=`, `intent=`, `name=value` |
| `SpacesAroundOperators: BinaryArithmetic: Both` | `whitespace-plusminus=true`, `whitespace-multdiv=true` | ✅ (fprettify does not space `/` after a literal ending in `.`, e.g. `50./z1`) |
| `SpacesAroundOperators: Exponentiation: NoSpaces` | (default) | ✅ |
| `SpacesAroundOperators: Relational / RelationalLegacy: Both` | `whitespace-relational=true` | ✅ |
| `SpacesAroundOperators: LogicalBinary: Both` | `whitespace-logical=true` | ✅ |
| `SpacesAroundOperators: LogicalNot: Trailing` | (default) | ✅ `.not. x` |
| `SpacesAroundOperators: Comma: OnlyTrailing` | `whitespace-comma=true` | ✅ |
| `SpacesAroundOperators: Concat: Both` | `whitespace-concat=true` | ✅ (needs fprettify from GitHub master) |
| `SpacesAroundOperators: DoubleColon: Both` | `enable-decl=true`, `whitespace-decl=true` | ✅ |
| `SpacesAroundOperators: LeftParenthesisKeyword: OnlyLeading` | `whitespace-intrinsics=true` | ⚠️ Both give `if (`, `where (`, `select case (`. fprettify also gives `write (`, `read (`, `allocate (`, `open (`, ..., where Codee gives `write(`, `allocate(`. Setting it to `false` would give `if(` instead, which affects far more lines. |
| `SpacesAroundOperators: LeftParenthesis* / RightParenthesis*` (no padding inside parentheses) | (built in) | ✅ `intent(  out)` → `intent(out)` |
| (no Codee equivalent) `%` component selector | `whitespace-type=false` | ✅ no spaces around `%`, like Codee |
| `RemoveConsecutiveWhitespace: true` | `strip-comments=true`, `comment-spacing=1`, plus built-in operator spacing | ⚠️ collapses alignment padding in declarations and before inline comments. Whitespace that fprettify does not handle stays as it is. |
| `RemoveTrailingWhitespace: true` | (built in) | ✅ |
| `use ..., only :` (Codee output) | — | ❌ fprettify always writes `only:`. This is hard-coded. |
| `KindKeywordPrefix: AddAlways` | — | ❌ `real(kind_phys)` is not rewritten as `real(kind=kind_phys)` |
| `DoubleColonSeparator: AddAlways` | — | ❌ |
| `EndStatementSeparation: Separated` | `whitespace-intrinsics=true` | ✅ `enddo` → `end do`, `endif` → `end if`, etc. Neither tool changes `elseif` to `else if`. |
| `EndStatementFormat: EndStructureAndName` | — | ❌ a bare `end` is not expanded to `end subroutine foo` |
| `ConsecutiveEmptyLines: MaxToKeep: 1` | (built in) | ✅ runs of blank lines collapse to one |
| `ConsecutiveEmptyLines: BetweenProcedures: 1, RemoveAtStartOfFile, RemoveAtEndOfFile` | — | ❌ fprettify does not add a missing blank line between procedures, and keeps one blank line at the start or end of a file |
| `RemoveSemicolons`, `SeparateMultipleInlineStatements` | — | ❌ |
| `EnsureNewlineAtEOF`, `EndOfLineNormalization: Unix` | (built in) | ✅ fprettify writes `\n` line endings and a final newline |
| Long comments wrapped at `ColumnLimit` (Codee output) | — | ❌ |
| (no Codee equivalent) | `strict-indent=true` | re-indents nested and labelled `do` loops strictly, as Codee does |

### fprettify vs Codee: remaining differences

In the 13 files that Codee actually formatted (see below), Codee changed about
5,600 lines of `original`. About 2,650 lines still differ between
`fprettify-ccpp-framework` and `codee-ccpp-framework`. A rough breakdown
(approximate; a line is counted under the first category that explains it):

| Lines | Cause |
|------:|-------|
| ~850 | changed line count: `use` lists split one item per line, long lines and comments split, blank lines removed |
| ~650 | continuation-line indentation (alignment in fprettify, double indent in Codee) |
| ~600 | `kind=` prefix added by Codee |
| ~300 | `write (`/`allocate (` (fprettify) vs `write(`/`allocate(` (Codee) |
| ~120 | identifiers lowercased by Codee |
| ~50 | comments in column 1 |
| ~90 | other: `fmt = ` in I/O lists, `only :`, `end` statements, lines split at different places, ... |

## 4. Linting with fortitude (CAM-SIMA rules)

### Background: CAM-SIMA has no formatter configuration

We searched [ESCOMP/CAM-SIMA](https://github.com/ESCOMP/CAM-SIMA/tree/development)
(`development` and `main`), [ESCOMP/atmospheric_physics](https://github.com/ESCOMP/atmospheric_physics)
and [ESCOMP/CAM-SIMA-docs](https://github.com/ESCOMP/CAM-SIMA-docs) in December
2026: every file, plus all issues and pull requests. None has an fprettify
(`.fprettify.rc`), Codee or other formatter configuration, and none mentions
fprettify. The only fprettify mention in the ESCOMP organization is the open
CTSM issue [ESCOMP/CTSM#2145](https://github.com/ESCOMP/CTSM/issues/2145)
("Start using a FORTRAN formatter ...", 2023). No formatter was ever chosen
there.

Instead, CAM-SIMA's CI
([`cam_sima_fortran_ci.yml`](https://github.com/ESCOMP/CAM-SIMA/blob/development/.github/workflows/cam_sima_fortran_ci.yml))
lints the Fortran files that a pull request adds or changes, using fortitude and
two configurations:

- `fortitude-errors.toml` selects 22 rules. Any violation **fails** the CI job.
- `fortitude.toml` selects all other rules (`select = ['ALL']` minus an ignore
  list that includes the 22 error rules). It sets `line-length = 132`, lowercase
  keywords, single-quoted strings, and preview rules. Its violations are reported
  as warnings and do not fail the job.

Both set `fix = false`, so fortitude never changes the code.

### How fortitude differs from Codee and fprettify

- **It only lints.** fortitude reports violations and leaves the files alone.
  `fortitude check --fix` can fix some rules, such as trailing whitespace,
  `enddo` → `end do`, `.lt.` → `<`, a missing `::` or unnamed `end` statements,
  but CAM-SIMA's configuration switches fixes off. Nothing in fortitude
  re-indents code or breaks lines.
- **Most rules are about code content, not layout**: missing real kinds,
  old-style array literals, missing `implicit none` or `intent`, too many
  arguments, cyclomatic complexity, and so on. No formatter changes these,
  but Codee's static code analyzer takes care of many of them.
- **Its layout rules are few**: line length (`S001`), trailing whitespace
  (`S101`), missing newline at end of file (`S002`), spaces around `::` (`S103`),
  spaces inside brackets (`S104`), compound keywords such as `endif`/`enddo`/`elseif`
  (`S231`), keyword case (`S233`), and quote style (`S241`). It has **no rules
  for indentation, continuation lines, spaces around operators, or spaces after
  commas**.
- **The rest of the CAM coding standards is a document** that someone has to
  check by hand (see [below](#rules-that-must-be-checked-by-hand)).
- In CAM-SIMA's CI, only the files a pull request changes are linted. The CAM
  standards ask for legacy code to be improved when it is worked on, but they do
  not require whole files to be reformatted.

### Results

Numbers of violations per directory. Rules not listed separately have the same
counts in all four directories: they concern code content, which formatting does
not change.

| Rule | Configuration | `original` | `codee-ccpp-framework` | `codee-neptune` | `fprettify-ccpp-framework` |
|------|---------------|-----------:|-----------------------:|----------------:|---------------------------:|
| `MOD021` deprecated relational operator (`.lt.`, ...) | errors | 43 | 0 | 0 | 0 |
| `S061` unnamed `end` statement | errors | 5 | 1 | 1 | 5 |
| `S071` variable declaration missing `::` | errors | 3 | 0 | 0 | 3 |
| all other error rules (real literals without kind, old-style array literals, ...) | errors | 443 | 443 | 443 | 443 |
| **Total errors** (fail CAM-SIMA's CI) | | **494** | **444** | **444** | **451** |
| `S231` missing space in `endif`, `enddo`, `elseif` | warnings | 572 | 92 | 92 | 40 |
| `S101` trailing whitespace | warnings | 334 | 63 | 63 | 0 |
| `S104` space after opening bracket | warnings | 116 | 0 | 0 | 0 |
| `S233` uppercase keywords (`DEALLOCATE`, `IF`, `THEN`, ...) | warnings | 81 | 0 | 0 | 0 |
| `S103` missing space around `::` | warnings | 38 | 0 | 0 | 0 |
| `S001` line longer than 132 characters | warnings | 34 | 28 | 28 | 3 |
| `S002` missing newline at end of file | warnings | 1 | 0 | 0 | 0 |
| all other warning rules (array declarations, complexity, pointer initialization, ...) | warnings | 1100 | 1100 | 1100 | 1100 |
| **Total warnings** | | **2276** | **1283** | **1283** | **1143** |

- **No formatter output passes CAM-SIMA's CI.** About 440 error violations are
  about code content, mostly real literals without a kind suffix (`C021`, 363).
  Someone has to fix those by hand, whichever formatter is used.
- **fprettify leaves the fewest layout warnings**: 43 (40 `elseif`, and 3
  comment lines over 132 characters).
- **Codee leaves 183**, but 128 of them are in the two files it could not
  format (see [Worth knowing](#5-worth-knowing)). In the 13 files it did format,
  39 `elseif` remain, plus 16 lines over 132 characters. All 16 are code lines
  with a trailing comment, which Codee does not break even though `ColumnLimit`
  is 120.
- **Codee does better on the error rules.** It names `end` statements (`S061`)
  and adds a missing `::` (`S071`). fprettify can do neither.
- **Neither formatter changes `elseif` to `else if`** (`S231`).
- fortitude reports syntax errors (`E001`) in the same two files that Codee
  skips, and leaves some rules unchecked in them (see
  [Worth knowing](#5-worth-knowing)).

### Rules that must be checked by hand

The [CAM coding standards](https://escomp.github.io/CAM-SIMA-docs/development/cam-coding-standards/)
contain rules that fortitude, with CAM-SIMA's configuration, does not check.
Someone has to check these by hand, usually in code review. Where Codee or
fprettify can enforce a rule, the note says so.

**Layout** (section "Indentation and style"):

- Indentation follows scope: indent each new scope (`module`, `subroutine`,
  `if`, `do`, ...), 2 spaces recommended, at least consistent within a module.
  Codee and fprettify both enforce this.
- Continuation lines are indented 4 spaces or aligned with similar lines in the
  statement. Codee's `ContinuationIndentSize: DoubleIndentSize` gives 4 with a
  2-space indent; fprettify aligns.
- Spaces before and after operators, and after commas **except in a dimensions
  list**, e.g. `dimension(:,:)`. Codee can do this with
  `CommaInArrayDeclDimensions: NoSpaces`. The ccpp-framework and NEPTUNE rules
  both produce `dimension(:, :)`. fprettify cannot leave out the space in
  dimension lists only.
- A space after `if`, `else`, `end`, `do` and `while`. fortitude's `S231` only
  catches keywords written together (`endif`, `enddo`, `elseif`), not `if(` or
  `while(`.
- `only:`, not `only :`. Codee has no option for this and keeps whatever is
  there: its output keeps 105 cases of `only :` from `original`. fprettify always
  writes `only:`.
- When aligning code, commas go right after a symbol.

**General**: comments explain purpose or non-obvious information, are kept
correct, do not restate the code, and do not keep old code "for later".

**MUST**:

- Every namelist variable of each active namelist group is present in the
  namelist file.
- Namelist variables, except logicals, are initialized to invalid values
  (integer `-HUGE(1)`, real `NaN`, character `'UNSET'`).
- Functions have no side effects and carry the `pure` keyword.
- Type and procedure declarations use `::`. (fortitude's `S071` checks variable
  declarations only.)
- Optional arguments are passed by keyword.
- Local pointers are initialized, by default with `nullify`, before any other
  statement. (fortitude's `C082` only catches initialization on the declaration
  line.)
- Variables on the physics grid declare their horizontal dimension with `pcols`.
- Real literals include the decimal point, e.g. `2._r8`, not `2_r8`. (fortitude's
  `C021` and `C022` check the kind, not the decimal point.)

**SHOULD**:

- Avoid preprocessor directives (`#if`, `#ifdef`); use runtime logic.
- Keep formulas short; use temporary variables.
- Use subroutines instead of repeated, copied code.
- Avoid side effects in subroutines; use `pure` where possible. Functions that
  cannot be `pure` say why in a comment.
- List dummy arguments one per line (related ones may be grouped), in the order
  of the argument list.
- Avoid pointers as dummy arguments.
- Declare private module procedures `private` in the module header.
- The module name matches the file name.
- Bring `use` statements in at the smallest possible scope.

> **The two descriptions of the standards disagree.**
> [atmospheric_physics' `doc/Code-style.md`](https://github.com/ESCOMP/atmospheric_physics/blob/main/doc/Code-style.md)
> calls itself a distillation of the CAM coding standards, but recommends a
> 3-space indent and 5-space continuation lines. The
> [CAM-SIMA-docs page](https://escomp.github.io/CAM-SIMA-docs/development/cam-coding-standards/)
> says 2 and 4. This README follows the CAM-SIMA-docs page.

### Turning this into a formatter configuration

The CAM layout rules are short, so it is easy to write a `.codee-format` or
`.fprettify.rc` that produces code satisfying fortitude's layout rules plus the
hand-checked layout rules above. Most settings already exist in this repository's
ccpp-framework configurations. The main changes:

| CAM rule | Codee (`.codee-format`) | fprettify (`.fprettify.rc`) |
|----------|-------------------------|-----------------------------|
| 2-space indent | `IndentSize: 2` | `indent=2` |
| lines under 133 characters (fortitude `S001`, 132) | `ColumnLimit: 132` | `line-length=132` |
| continuation lines indented 4 or aligned | `ContinuationIndentSize: DoubleIndentSize` | (built in: aligned) |
| no space after commas in dimension lists | `CommaInArrayDeclDimensions: NoSpaces` | not possible |
| `end if`, `end do` (fortitude `S231`) | `EndStatementSeparation: Separated` | `whitespace-intrinsics=true` |
| named `end` statements (fortitude `S061`, error) | `EndStatementFormat: EndStructureAndName` | not possible |
| `::` in declarations (fortitude `S071`/`S103`) | `DoubleColonSeparator: AddAlways`, `DoubleColon: Both` | `enable-decl=true`, `whitespace-decl=true` (spacing only) |
| symbolic relational operators (fortitude `MOD021`, error) | `RelationalOperators: UseSymbols` | `enable-replacements=true`, `c-relations=true` |
| lowercase keywords (fortitude `S233`) | `Casing: Keywords: Lowercase` | `case=[1,1,1,1]` |
| `only:` | not possible (kept as is) | (built in) |
| no trailing whitespace, no semicolons | `RemoveTrailingWhitespace`, `RemoveSemicolons`, `SeparateMultipleInlineStatements` | trailing whitespace only (built in) |

Neither formatter fixes `elseif` → `else if` or the content rules. Running
`fortitude check --fix` with selected rules after formatting could handle
`elseif` and some of the others.

## 5. Worth knowing

The Codee problems below are written up for the Codee developers, with minimal
test cases, in [`codee-bug-reports`](codee-bug-reports/README.md).

- **Codee skipped two files.** In both Codee directories,
  `tempo_v3/module_mp_tempo_driver.F90` and `tempo_v3/module_mp_tempo_tables.F90`
  are **completely unformatted**, identical to `original`. Each contains a
  continued `open(...)` statement with a preprocessor block in the middle, which
  Codee reports as `Syntax error: Unexpected source construct` (see `log.codee`):

  ```fortran
  open(unit=mp_unit, file=filename, form='unformatted', status='old', access='stream', &
    action='read', iostat=istat &
  #ifndef TEMPO_IGNORE_CONVERT_ARG
    , convert='big_endian' &
  #endif
    )
  ```

  By default (`--on-error skip`) Codee does not format a file that contains a
  syntax error. `--on-error force` formats it anyway, but indents the `#ifndef`
  and `#endif` lines, and the result no longer compiles.

  fortitude has the same problem with these two files. It reports a syntax error
  (`E001`) in each, still lints them, but warns that results from its syntax
  tree may be unreliable (`fortitude-errors.toml`). With `fortitude.toml` it
  drops all syntax-tree-based violations after the error, so the warning counts
  for these two files are incomplete.

  fprettify formats both files. They therefore differ much more between
  `fprettify-ccpp-framework` and `codee-ccpp-framework` than the other files do,
  and the numbers in the previous section leave them out.
- **Codee needs three passes.** The first pass splits `use ..., only:` lists one
  item per line (`AlignUseItems`) and aligns the new continuation lines under the
  first item. The second pass re-indents them by `ContinuationIndentSize` (about
  500 lines in 10 files). The third pass changes nothing.
- **Codee broke one Doxygen comment.** On the second pass it wraps a long `!>`
  comment in `tempo_v3/module_mp_tempo_params.F90` at `ColumnLimit` and writes
  the wrapped part as `!for rain and`, dropping the `!>` Doxygen marker and the
  space. It wraps only on the second pass because the original line ends in a
  blank, which the first pass removes.
- **fprettify needs three passes too.** Pass 1 reformats every file, and splits
  one 150-character statement in `mp_tempo.F90` without formatting the pieces.
  Pass 2 formats them (`if (mpirank==mpiroot) write(*,*) &` becomes
  `if (mpirank == mpiroot) write (*, *) &`). Pass 3 changes nothing.
- **Some lines stay over 120 characters with fprettify.** `log.fprettify` (from
  the last pass) holds 133 `auto indentation failed due to chars limit` warnings.
  They refer to only 9 places, because fprettify repeats the warning several times
  for the same place:
  - 6 comment lines (`mp_tempo.F90`, `module_mp_tempo_cfgs.F90`,
    `module_mp_tempo_params.F90`, `module_mp_tempo_tables.F90`)
  - 2 long string literals (`module_mp_tempo_driver.F90`)
  - 1 continuation line in `mp_tempo_condensation.F90` that fprettify
    right-aligns to end at column 120

  Codee wraps the long comments. It also skips the driver file entirely.
- Both tools recognize the `.F90` (preprocessed) extension without extra
  options.
