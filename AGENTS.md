# AGENTS.md

Repository rules for `veragem`. These apply to every contributor, human or AI-assisted.
[CONTRIBUTING.md](CONTRIBUTING.md) has the template's rules (what is ERB and what is plain, the
copies this repository's harness keeps), the checks and the release. The rules below hold here and
in every gem veragem generates (`template/AGENTS.md.erb`): no test keeps the two in step, so change
both.

## 1. Lints and Types

RuboCop runs with its defaults, a few cops beyond them, and every new cop as it ships
(`NewCops: enable`), its Minitest, packaging, performance, Rake and RBS extensions on, and the
project indexed first (`UseProjectIndex`, the rubydex gem) for the cops that look across files
(`.rubocop.yml`); it inspects `sig/`'s signatures too. Steep checks `lib/` against the signatures
in `sig/`, its `strict` diagnostics on (`Steepfile`): every method of `lib/` is declared in `sig/`,
a warning fails as an error does, and so does a call on an untyped receiver (`rake steep:typed`,
from `steep stats`). Gemfile.lock pins both, so the verdict is the same locally and in CI. YARD
documents `lib/`, and yard-lint holds it (`.yard-lint.yml`).

The shell is held as the code is: shfmt formats it (`.editorconfig` holds its style) and it passes
ShellCheck. The Nix is nixfmt's, and passes nixf-diagnose and deadnix. The workflows pass actionlint
and, with Dependabot's configuration, zizmor's security audit.

### 1.1. RuboCop

- Before finishing, check the files you changed since your branch left main with
  `bundle exec rake rubocop:changed` (every file where there is no origin/main yet).
- Fix offenses with `bundle exec rubocop -a FILES`. Don't use `-A` unless asked.
- If an offense is unclear, run `bundle exec rubocop --explain Department/CopName`.
- Don't edit `.rubocop.yml` to make offenses go away.
- When an offense has to stay, disable the cop on that line, or the next (`# rubocop:disable-next`
  on the line above), and say why:
  `# rubocop:disable Department/CopName -- the reason`.

### 1.2. YARD

- Every public object of `lib/` is documented (yard-lint, at 100% coverage; `.yardopts` keeps the
  public API): what it is for, then its tags -- each `@param`, `@yield`, `@return` and `@raise`, in
  that order (Tags/Order) -- their types the signatures' in YARD's syntax (`Array<String>`,
  `Hash{Symbol => String}`, `String, nil`), but a constructor's `@return`, which names its class in
  full (`@return [Veragem::Record]`): YARD documents `initialize` as `.new`, and puts the class's
  bare name, which yard-lint cannot resolve, for `void`. A private one takes a comment only as §2
  has it, and no tags: its signature holds its types.
- `bundle exec rake yard_lint` lints it (`yard-lint lib --stats`); `bundle exec rake yard` writes
  it to `doc/`.
- `bundle exec yard list --query '@return && @param'` lists the objects a query of the tags
  matches.
- `bundle exec rake graph` prints the classes and modules as a Graphviz graph
  (`yard graph --protected --private --full --dependencies`): `| dot -Tsvg -o graph.svg`.

### 1.3. Types: signatures by hand, TypeProf to start them

`sig/` is written by hand and Steep holds `lib/` to it, so every method's types are there, a private
one's too (it has no YARD tags): look a method's up in `sig/veragem.rbs`.
`bundle exec rake typeprof` prints the signatures TypeProf infers from `lib/`: a start for a new
method's, never a replacement for reading them -- it says `untyped` where it cannot tell. A
signature is as narrow as the code allows: `untyped` only where the value truly is any value, and a
call on one fails `rake steep:typed` until `when String` or an assertion (`value #: String`) narrows
it (`value.is_a?(String)` is itself such a call). A library Steep has no signatures of is an error
to it: name one that ships them in the Steepfile (`library "json"`), take a gem's from
gem_rbs_collection (`template/CONTRIBUTING.md.erb`), and declare in `sig/` what `lib/` calls of one
with none. When a diagnostic has to stay, ignore it on its line, the reason on the line above (text
after the diagnostic's name voids the ignore; an ignore leaves an untyped call untyped):

```ruby
# the library's signature lacks the method
value = client.fetch # steep:ignore NoMethod
```

## 2. Comments: only what is essential

A comment says what the code cannot: why it is so, the source it follows, the constraint it keeps.
Make it concise and precise -- a line where a line does -- and never restate the code: that is
noise, and it goes stale. A change that falsifies a comment rewrites it.

## 3. Commits

[Conventional Commits](https://www.conventionalcommits.org/) are enforced by `cog check` locally and
in CI. The changelog is generated from the commits (`cliff.toml`) and shows each one's subject
alone, so a subject is user-facing text, and a commit holds only the change its subject names:
anything else gets its own commit. The changelog lists every commit cog checks but the release's
own, `chore` and `ci` as Miscellaneous Tasks, and `!` or a `BREAKING CHANGE` footer lists a commit
first:

```
feat(template): the gem as a Nix package, and a command's OCI image
fix(template): keep exe/NAME executable
docs: explain the template's ERB values
```

The git hooks (`bundle exec rake hooks`) check the same before a commit and a push; never bypass
them with `--no-verify`. `git revert` writes `Revert "..."`, which CI refuses: reword it as
`revert: ...`.

## 4. Before you claim a change is done

Run `bundle exec rake checks`, and for a change to the template the smoke test too
(`nix develop --command dev/smoke.sh`). `rake checks` runs CI's gates: RuboCop, Steep, the tests
with every line, branch and method covered and no warning of their own, yard-lint, bundler-audit,
dprint, the commit messages, the shell, the workflows, the links (CI's, monthly), the mutations of
the changed lines (CI's, of every line), and the flake's checks. It stops at the first that fails:
run the rest by name (`bundle exec rake mutation:changed nix`). Reporting "done" on a change that
has not passed it is the one thing that wastes the most time here.

A fix comes with a test that fails without it: run it before the fix, then after. The gates hold
what the tests run, so they pass code nothing needs, which a change deletes rather than hides:

- a signature with no method behind it (Steep accepts one), a `require` nothing needs, a constant
  nothing reads;
- an option no test sets: its default alone runs;
- code kept from coverage (`# simplecov:disable`, a `.simplecov` skip): mutineer scores no mutant no
  test runs, so it passes both. `.simplecov` skips only what loads before coverage starts
  (`version.rb`), and `.mutineer.yml` ignores only a mutant that keeps the behaviour, with its
  reason.

If a check fails for reasons unrelated to your change, say so explicitly rather than working
around it -- a broken check that everyone routes around stops protecting anything.
