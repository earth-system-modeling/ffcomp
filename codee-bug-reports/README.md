# Codee formatter bug reports

These are the problems we hit while formatting the TEMPO microphysics sources
(free-form Fortran, `.F90`) with `codee format`. Each one has a small,
self-contained test case in [`cases/`](cases). The test cases are valid Fortran:
`gfortran -cpp -fsyntax-only` accepts all of them.

| # | Problem | Test case |
|---|---------|-----------|
| 1 | A file with a preprocessor directive inside a continued statement is reported as a syntax error and not formatted at all | `cases/1_cpp_in_continuation.F90` |
| 2 | Formatting is not idempotent: `use ..., only:` lists split by `AlignUseItems` are re-indented on a second pass | `cases/2_use_only.F90` |
| 3 | Wrapping a long `!>` or `!<` Doxygen comment drops the comment marker on the continuation line, and with a trailing blank the wrap happens only on a second pass | `cases/3a_doxygen_comment_prefix.F90`, `cases/3b_doxygen_comment_trailing_blank.F90` |
| 4 | Spacing around `=` in I/O control lists is inconsistent: some keyword specifiers are treated as assignments | `cases/4_io_keyword_spacing.F90` |

## Environment

- Codee 2026.1.2 (rev 6838b1c8af60), free formatter, `codee-2026.1.2-linux-x86_64.tar.gz`
- Linux x86_64 (AlmaLinux 10.1 under WSL2)
- All four problems occur with Codee's **default preset** (no `.codee-format`)
  and with the NCAR ccpp-framework style
  ([`../codee-ccpp-framework/.codee-format`](../codee-ccpp-framework/.codee-format)).
  The output below uses the default preset unless noted. The ccpp-framework
  style uses `ColumnLimit: 120` instead of 100, so lines break at different
  places, but the problems are the same.

## How to reproduce

[`reproduce.sh`](reproduce.sh) copies each test case to a temporary directory,
runs `codee format --verbose` on it three times, and prints Codee's summary and
the diff produced by each pass. The files in `cases/` are left unchanged.

```bash
# default preset (the temporary directory has no .codee-format)
CODEE=/path/to/codee ./reproduce.sh

# with the ccpp-framework style
CODEE=/path/to/codee ./reproduce.sh ../codee-ccpp-framework/.codee-format
```

To run one case by hand, copy it somewhere without a `.codee-format` in any
parent directory and run `codee format --verbose <file>`. Run it again to see
the second-pass changes.

---

## 1. Preprocessor directive inside a continued statement: file not formatted

`cases/1_cpp_in_continuation.F90`:

```fortran
   open(unit=mp_unit, file=filename, form='unformatted', status='old', access='stream', &
     action='read', iostat=istat &
#ifndef TEMPO_IGNORE_CONVERT_ARG
     , convert='big_endian' &
#endif
   )
```

**Actual**: Codee reports a syntax error and leaves the **whole file**
unformatted:

```
warning: 1_cpp_in_continuation.F90:6:4: Syntax error: Unexpected source construct
info: 1 parsed file, 0 formatted files, 0 detected formatting issues (0 fixed)
```

(With the ccpp-framework style, which lists `TEMPO_IGNORE_CONVERT_ARG` under
`MacroIdentifiers`, the error moves to `7:28`, but the result is the same.)

**Expected**: the file is formatted. The code is valid whether or not the macro
is defined (`gfortran -cpp` and `gfortran -cpp -DTEMPO_IGNORE_CONVERT_ARG` both
compile it), and the directives are in column 1. Ideally Codee keeps the
directive lines unchanged in column 1 and formats the statement around them.

**Notes**

- This does not depend on `open` or on the leading-comma style. We get the same
  error for any directive inside a continued statement: an `#ifndef`/`#endif`
  pair around a middle argument with a trailing comma, an `#ifdef`/`#else`/`#endif`
  block, a `call` with a conditional argument, and an arithmetic assignment
  continued across an `#ifdef`. The same `open` statement without the directive
  lines formats fine.
- `--on-error force` is no workaround: it indents `#ifndef` and `#endif`, and
  gfortran then fails to compile the file (`Syntax error in OPEN statement`):

  ```fortran
    open(unit = mp_unit, file=filename, form='unformatted', status='old', access='stream', &
        action='read', iostat=istat &
        #ifndef TEMPO_IGNORE_CONVERT_ARG
    , convert='big_endian' &
        #endif
    )
  ```

- **Impact**: two of the 15 TEMPO files (`module_mp_tempo_driver.F90`,
  `module_mp_tempo_tables.F90`, 1,500 lines between them) cannot be formatted at
  all because of one such statement each.

---

## 2. `use ..., only:` lists: formatting is not idempotent

`cases/2_use_only.F90`:

```fortran
module use_only
   use iso_fortran_env, only: int8, int16, int32, int64
   implicit none
end module use_only
```

**Actual**: pass 1 splits the list one item per line (`AlignUseItems: Kind: OneItemPerLine`,
the default) and aligns the continuation lines under the first item:

```fortran
  use iso_fortran_env, only: int8, &
                             int16, &
                             int32, &
                             int64
```

Pass 2 re-indents the same lines with `ContinuationIndentSize: DoubleIndentSize`:

```fortran
  use iso_fortran_env, only: int8, &
      int16, &
      int32, &
      int64
```

Pass 3 changes nothing.

**Expected**: a single pass produces the final result, whichever indentation is
intended. A second run of the formatter on its own output should report
`0 formatted files`. As it is, a CI check of the form
`codee format . && git diff --exit-code` fails on code that was just formatted.

**Impact**: in the TEMPO sources the second pass changes about 500 lines in
10 of 13 files. We have to run `codee format` until it reports
`0 formatted files`.

---

## 3. Wrapped Doxygen comments lose their marker

### 3a. `!>` and `!<` become `!` on the continuation line

`cases/3a_doxygen_comment_prefix.F90` has the same over-long comment four times,
with the markers `!`, `!!`, `!>` and `!<`.

**Actual** (pass 1):

```fortran
  ! coefficients are from from Ferrier 1994 and Thompson et al 2008 and some more words to make this
  ! line long enough to wrap around
  !! coefficients are from from Ferrier 1994 and Thompson et al 2008 and some more words to make
  !! this line long enough to wrap around
  !> coefficients are from from Ferrier 1994 and Thompson et al 2008 and some more words to make
  !this line long enough to wrap around
  !< coefficients are from from Ferrier 1994 and Thompson et al 2008 and some more words to make
  !this line long enough to wrap around
```

`!` and `!!` are carried over to the new line correctly. For `!>` and `!<`,
the new line starts with a bare `!` and the following space is lost as well.

**Expected**: the continuation of a `!>` or `!<` comment starts with `!>` / `!<`
plus a space, or with `!!` plus a space, which Doxygen reads as a continuation
of the same block. Wrapping it as `!text` takes the text out of the Doxygen
documentation and leaves a comment without a space after `!`.

### 3b. A trailing blank delays the wrap to the second pass

`cases/3b_doxygen_comment_trailing_blank.F90` has an over-long `!>` comment line
that ends in a blank (as in the original TEMPO source).

**Actual**: pass 1 re-indents the line and removes the trailing blank but does
not wrap it, although it is longer than `ColumnLimit`. Pass 2 then wraps it,
with the problem from 3a:

```fortran
  !> coefficients are from from [Ferrier
  !(1994)](https://doi.org/10.1175/1520-0469(1994)051<0249:ADMMPF>2.0.CO;2) for rain and
```

(ccpp-framework style, `ColumnLimit: 120`:)

```fortran
  !> coefficients are from from [Ferrier (1994)](https://doi.org/10.1175/1520-0469(1994)051<0249:ADMMPF>2.0.CO;2) for
  !rain and
```

Without the trailing blank, the same line is wrapped on pass 1.

**Expected**: the line is wrapped on pass 1, as when there is no trailing blank,
and the marker is kept as in 3a.

**Impact**: `tempo_v3/module_mp_tempo_params.F90` ends up with a Doxygen
`@note` block whose continuation line `!for rain and` is no longer part of the
documentation.

> Note: `cases/3b_doxygen_comment_trailing_blank.F90` depends on the trailing
> blank at the end of line 3. Editors that strip trailing whitespace on save
> will remove it.

---

## 4. Inconsistent spacing around `=` in I/O control lists

We found this one while narrowing down problem 1.

`cases/4_io_keyword_spacing.F90`, **actual** (pass 1; same with the default
preset and the ccpp-framework style):

```fortran
  open(unit = u, file=f, status='old')
  open(u, file=f, status='old')
  write(msg, fmt = '(a)') 'x'
  write(unit=u, fmt='(a)') 'x'
  write(u, '(a)') 'x'
  read(unit=u, fmt=*) msg
  close(unit = u)
  inquire(unit = u, name=f)
```

`unit=` in `open`, `close` and `inquire`, and `fmt=` after a positional unit in
`write`, get spaces. Every other specifier, including `unit=` and `fmt=` in
`write(unit=u, fmt=...)`, gets none.

**Expected**: all specifiers in an I/O control list are formatted alike, using
the `SpacesAroundOperators: KeywordAssignment` setting, so `NoSpaces` gives
`open(unit=u, file=f, status='old')`, `write(msg, fmt='(a)')`, and so on.

**Analysis**: the spaced specifiers follow the `SpacesAroundOperators: Assignment`
setting, not `KeywordAssignment`. With `--style "{SpacesAroundOperators: {Assignment: NoSpaces}}"`
the stray spaces go away. With `KeywordAssignment: Both`, every specifier gets
spaces, including the ones above. So the first `unit=` in `open`/`close`/`inquire`,
and `fmt=` after a positional unit in `write`, seem to be parsed as assignments.
