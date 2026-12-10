# tests/servers/lsp: cases whose literal the current language does not compile

The corpus is the converter's output (`convert/`, then `maxon qualify`, then `maxon fix`). A case whose
source literal the current language does not compile takes one of three outcomes, named below with its
reason: REMOVED, REWRITTEN or UN-SKIPPED. A literal whose error is the point of its case (the diagnostics
cases, the refused-body cases, an unterminated block, a document the formatter refuses) keeps that error,
and is listed only where text around that error is rewritten. A bare `int` in a literal is rewritten to a
typed range where it is incidental, and stays where it is the case's subject (`diagnostics-probe` and the
cases below that name it).

## REMOVED

- `completion-offers-no-raw-surface-field-to-a-scriptlib-reader`: a scriptlib package is refused (E3182, #423).
- `diagnostics-a-script-calling-a-scriptlib-package-publishes-nothing`: a scriptlib package is refused (E3182, #423).
- `diagnostics-project-a-discarded-pure-sibling-result-is-reported`: the lint rules are not checked (#414).
- `diagnostics-project-an-unused-variable-behind-a-sibling-call-is-reported`: the lint rules are not checked (#414).
- `quick-fix-a-discarded-pure-result-is-deleted-only-when-its-arguments-have-no-effects`: the lint rules are not checked (#414).
- `quick-fix-a-dropped-impure-result-is-discarded-by-its-quick-fix`: the lint rules are not checked (#414).
- `quick-fix-an-unused-declaration-is-deleted-with-its-comment-by-its-quick-fix`: the lint rules are not checked (#414).
- `quick-fix-an-unused-export-is-fixed-from-the-project-check`: the lint rules are not checked (#414).
- `quick-fix-an-unused-local-bound-to-a-literal-is-deleted-by-its-quick-fix`: the lint rules are not checked (#414).
- `quick-fix-fix-all-in-this-file-applies-every-quick-fix-of-the-document`: every fix it applies is a lint finding (#414).
- `quick-fix-an-unneeded-cast-and-a-var-never-reassigned-have-quick-fixes`: the style rules E3010 and E3077 are not checked.
- `diagnostics-project-an-extension-edited-to-stop-storing-a-binding-clears-the-conformer-in-another-file`: no diagnostic refuses an extension that stores an associated type.
- `diagnostics-project-an-extension-edited-to-store-a-binding-reports-at-the-conformer-in-another-file`: no diagnostic refuses an extension that stores an associated type.
- `semantictokens-a-qualified-method-declaration-names-its-type`: `function Type.method(` is not a declaration.
- `semantictokens-qualifier-positions` (both cases): the shared grammar fixture is written in region capability words the language does not have.
- `format-constructs` (four cases) and `format-literals` (two cases): each re-indents unindented code, and code with no indentation does not parse, so the formatter refuses it.
- `format-indent`, the cases on nested code, type fields, else blocks and `insertSpaces`: each re-indents unindented code, which does not parse.
- `hover-comments`, the two block-comment cases: a block comment is refused.
- `position-edges`, the two CRLF cases: a carriage return is refused.
- `receiver-type-a-local-in-an-unterminated-method-is-not-a-field`: it asks hover inside a body that does not parse, which answers nothing; the refused-body cases hold that.
- `hover-capability-a-binding-inside-a-block-is-read-only` and `hover-capability-a-binding-outside-a-block-is-mutable`: there is no `modify` block.
- `hover-capability-a-reply-claims-no-obligation`: a `Reply` is answered once and the compiler tracks it, so the obligation the case says goes untracked does not exist.
- `hover-capability-words`, the case on a binding named `immutable`: a capability word is reserved and names no binding.
- `diagnostics-project-an-interface-moved-to-another-file-rechecks-its-callers`: a declaration of another directory is named with its module, so moving `Store` between directories changes the caller's bytes.
- `a-renamed-file-across-directories-is-not-folded-twice`: a bare call into another directory is refused (E3004), so one unchanged call cannot reach a declaration moved between directories.
- `diagnostics-project-a-hygiene-finding-is-withheld-beside-a-whole-program-claim` and its `-after-the-project-check` case: the unneeded cast (E3010) and the unused binding are not checked, so no hygiene finding exists to withhold.
- `diagnostics-project-a-runtime-file-still-refuses-a-managed-value` (E3153) and `diagnostics-project-a-runtime-file-still-refuses-export` (E3154): a runtime source file may name a managed value and declare an `export`; no build refuses either.

## REWRITTEN

Forms the current language spells another way:

- `definition-members`: `function Printable.print()` is a plain method, `var text string` is `String`, `type Message is Printable` is `implements` and every field of a type body is `var x as T`.
- `hover-declarations` and `completion-declarations`: `type MyType is TestInterface` is `implements` and every field of a type body is `var x as T`.
- `hover-values`: `greetDocument` and its needle spell the type `String`.
- `cursor-boundary`: the token that begins where `name` ends is a `)`, in `let z = (name)`.
- `hover-capability-a-may-wait-function-names-its-chain`: `transfer` awaits a reply from the service `Ledger`, and the needle is the chain the holder-may-wait refusal prints.
- `definition-typenames`, `hover-docs`, `hover-types`, `symbols-document`: every field of a type body is `var x as T`, and its positions follow.

Literals the current language refuses as written:

- `buffer-features-answer-for-a-non-file-document`, `semantictokens-type-references`: a type and a factory the fixture named but did not declare.
- `capability-agreement`, `completion-members`, `docsync-documents`, `folding-ranges`, `hover-probe`, `lifecycle-session`, `hover-values` (`chainedInitializerDocument`, `piDocument`, `solarDocument`): `main` returned a bare `int`.
- `definition-resolves-a-keyword-spelled-name`, `definition-scope`, `definition-symbols`, `hover-a-trailing-doc-comment-documents-nothing`, `hover-builtins`, `hover-comments`, `hover-values` (`addCalledDocument`), `receiver-type-a-method-local-is-not-a-member`, `rename-symbols`, `semantictokens-full`: a bare `int` or `float`.
- `completion-offers-a-raw-surface-field-to-a-library-tier-reader`, `completion-offers-no-raw-surface-field`, `definition-refuses-a-raw-surface-field`: a `var` started from a bare number.
- `definition-resolves-a-bare-call-on-the-enclosing-type`, `definition-resolves-a-member-on-its-receivers-type`, `definition-resolves-a-method-declared-in-an-enum-body`, `receiver-type-a-no-end-form-opens-no-unterminated-block`, `definition-a-local-binding-wins-over-a-directory-of-its-name`, `diagnostics-project-a-member-error-behind-a-call-is-still-reported`, `diagnostics-project-a-positionless-unknown-type-is-not-stacked-at-line-one`, `diagnostics-project-a-sibling-name-while-editing-is-withheld`: arithmetic into a range that may overflow (E3057).
- `receiver-type-a-service-handle`, `receiver-type-a-dotted-type-argument`: arithmetic that may overflow, a method that changes `self` without `mutates self`, and a service owner dropped at a `return` (E3919); `main` owns the service and shuts it down.
- `diagnostics-project-a-closure-parameter-of-a-sibling-result-at-a-member-call-is-not-refused`, `diagnostics-project-a-union-replaced-by-a-type-of-its-name-reports-no-cycle`, `diagnostics-project-a-sibling-result-passed-to-a-generic-instance-method-is-not-a-mismatch`, `semantictokens-an-extension-reads-its-bases-type-parameters-as-types`: a borrowed value moved into a field or a return (E3900).
- `completion-in-an-extension-offers-the-extended-types-members`: `tally` returned a `bool` from a function declared to return a number.
- `definition-warm-corpus`: the rewritten file began a line with a space.
- `diagnostics-project-an-argument-of-another-alias-than-a-sibling-parameter-is-reported`: `300 as Small` is out of the range of `Small`.
- `diagnostics-probe`, `diagnostics-publish`, `diagnostics-project-granting-workspace-trust-checks-a-document-in-no-project-again`: the bare `int` the case is about is the return of `tick`, so `main` returns `ExitCode` and the bare `int` is the only error; `diagnostics-ranges` names `tick`, and `diagnostics-publish` counts the two top-level blocks.
- `diagnostics-scope`: an unneeded cast (E3010) is not checked, so the genuine defect is a cast to a bare `int` (E3005).
- `quick-fix-an-edit-is-ranged-in-utf-16-units-of-the-unsaved-buffer`: an unneeded cast (E3010) is not checked, so the quick fix replaces a cast target that does not fit (E3005).
- `quick-fix-a-buffer-differing-from-the-saved-file-only-in-a-comment-is-offered-no-repair`, `quick-fix-a-buffer-whose-tokens-differ-from-the-saved-file-is-offered-the-repair-of-its-own-text`: a self-assignment is not checked, so the finding is a discard of an existing value.
- `diagnostics-project-an-unmarked-let-initializer-that-calls-reports-in-its-file`: a static `create` that is one `return Self{...}` may initialise a `let`, so the factory binds a local first, and the message is the current one.
- `diagnostics-project-a-sibling-the-build-cannot-read-or-list-is-published-as-the-build-reports-it`: a build reports a source it cannot read as `cannot read '<path>': the file must exist and be readable` (E1904), where the system denies reading it (Windows); a dangling link in its place refuses the directory's listing at the link, `'<path>' cannot be listed: nothing that can be listed is there` (E1908), where no account can be denied reading (Posix, where the lanes run as root).
- `diagnostics-a-diagnostic-at-a-line-end-spans-the-whole-line-terminator`: a carriage return is refused, so the case asks the line feed only.
- `lifecycle-shutdown-while-a-project-check-runs-exits-promptly`: the generated siblings declared the same function names and an addition that may overflow.
- `lifecycle-shutdown-while-a-project-check-runs-exits-promptly`, `diagnostics-project-a-check-on-a-busy-project-still-answers-other-requests`: a document's first publish is its project's check, so the cases ask right behind the open, during that check, and hold that the project's load had begun and not ended when the last answer came.
- `hover-refuses-a-file-private-stdlib-member`: `String.sliceBytes` is not called that way; the file-private member is `List.slotOf`.
- `hover-names-a-shadowed-stdlib-type-as-the-author-writes-it`, `receiver-type-a-local-from-a-try-otherwise`: a field default and an index type the checker refuses.
- `hover-types-a-field-read-through-a-stdlib-value`: `Subprocess.run` answers a `CollectedOutput`, which has no `status`, so the fixture reads the field through `MxSubprocess.run` and `MxExecutable`; its own `StringArray` alias is not the parameter's type, so it names the standard library's.
- `diagnostics-project-declared-inputs-probe`: the project files it builds held blank lines inside a function body, grew a `let` list, moved a borrowed line into it and counted with an addition that may overflow.
- `definition-resolves-a-free-function-below-an-unterminated-type`, `receiver-type-an-unterminated-method-hides-its-locals-from-the-type`, `semantictokens-block-labels`: the fixture is indented with tabs and ends with a line feed, and keeps the error its case means; its positions follow. `semantictokens-block-labels` also names `Count` and `StringArray` where it named a bare `int` and an undeclared `IntArray`.
- `completion-does-not-reach-back-past-a-line`: one document per case, each indented with tabs and ending with a line feed. The first keeps the blank line it asks on, which is refused inside a body (E2010). The second keeps the unclosed call it asks after, with no blank line ahead of it.
- `hover-capability-probe` and the cases on its programs: `windowProgram` used `isolated` and `modify`; the other programs cast a sum to `ExitCode` (E3057) and return `0`; the needles name `frozen with` and `destructs self`.
- `hover-capability-words`, `semantictokens-capability-words`: the capability words are `mutates`, `consumes` and `frozen with`.
- `linkededit-ranges`: `function Countable.count()` is a plain method, the fields are `var x as T`, and the positions follow.
- `position-characters`, `position-probe`, `format-preserves`: the fixtures are indented with tabs.
- `semantictokens-a-function-type-names-no-parameter`, `semantictokens-primitives-are-types`: the function type syntax, and `cstring`, which is named only under the library tiers.
- `library-tier-project-probe`, `diagnostics-a-stdlib-file-*`, `diagnostics-a-runtime-*-file-*`, `completion-offers-a-raw-surface-field-to-a-library-tier-reader`: the tier files they open are ones the tree holds: `stdlib/system/filepath/FilePath.maxon`, `stdlib/net/http/HttpClient.maxon`, `stdlib/net/url/URL.maxon` and `runtime/timers.maxon`.
- `diagnostics-project-a-runtime-file-publishes-nothing-a-build-does-not-report`: the runtime declares no reserved `__` name, so the tier file it opens is one that calls `__Raw`; `diagnostics-project-a-runtime-file-reads-the-tiers-unmarked-types` opens `runtime/textops.maxon`, which names `strings.maxon`'s `StrRoom`.
- `diagnostics-project-a-runtime-file-*` buffers: a word is `Count`, the tier entry they call and name is `cpuFeatures` and the raw floor they call is `__Raw.threadContext()`.
- `diagnostics-ranges`: `nowhere` opens at character 31 of the tab-indented fixture line, so the range ends at 38.
- `diagnostics-project-two-independent-errors-are-both-published`: a build reports the initializer's call (E2045) before the undefined call (E3004), and the server publishes in the build's order.
- `diagnostics-project-a-typealias-declared-in-two-files-is-reported`: the edit re-sends the buffer's text unchanged, since a trailing blank line is refused (E2010).
- `diagnostics-project-a-superseded-check-is-abandoned`, `diagnostics-project-a-slow-check-of-one-project-does-not-delay-another-projects-check`: a document's first publish is its project's check, so the edit, and the second project's open, follow the open without waiting for a publish; the slow project's outcome is read behind a request about the quick one.
- `generate-ir`: the IR names a function `function main params`.
- `a-second-copy-of-the-library-does-not-kill-the-session`: the library module it copies is `stdlib/core/Array.maxon`.
- `project-roots-probe` and the cases on its fixture (the workspace-folder cases that cap the climb, `definition-does-not-root-above-the-client-root`, `definition-does-not-root-at-a-workspace-folder-holding-no-maxproj`): a bare call into another directory is refused (E3004), so the reader calls `decoy.outerOnly()`, and the positions follow.
- `definition-resolves-only-reachable-fields`, `completion-offers-only-reachable-fields`, `hover-renders-only-reachable-members`: a type of another directory is named with its module (`lib.Dial`); naming the unmarked `Gauge` there is refused at the resolve (E3008), which checks nothing of the program, so the hidden members are the unmarked `needle` and `turn` of the exported `Dial`, each read in a function of its own, since the check reads nothing of a function past a refusal. `definition-refuses-an-unmarked-field-from-an-extension-in-another-directory`: the extension names its type with its module, and reads each field in a method of its own; `completion-in-an-extension-offers-the-extended-types-members`: the extension names its type with its module.
- `completion-members`: the count is derived from the declarations: the 34 instance methods the compiler declares for `Array` and the 3 `public` instance methods of `stdlib/core/Array.maxon`; a static is not offered on a value (E3193 is its converse), and a library module the document's words do not reach is not in its project. The negative is `equalsByElements`, which `stdlib/core/Array.maxon` declares without `public`.
- `hover-names-a-shadowed-stdlib-type-as-the-author-writes-it`: the library's `FileInfo` is the compiler's own, so its field renders as the tables give it, `size FileSize`.
- `definition-prefers-the-open-buffer`: two files of one directory cannot declare one function, so the other copy is in `lib/`.
- `receiver-type-a-field-brand-means-its-own-files-alias`: a `typealias` holds for its whole directory, and an exported field names only an exported alias (E3167), so the helper is in `lib/` with an `export typealias Bag`, and the reader names `lib.Holder` and `lib.Tag`.
- `hover-capability-falls-back-to-the-text-when-the-check-is-stale` is `hover-capability-answers-for-the-edited-text-from-its-own-check`: a request after an edit is answered from the check of the edited text, so no hover reads a check of other text.
- `hover-values`, the chained initializer: the hover names the local's type as the check gave it, `Count`.
- `receiver-type-a-service-handle`: the message's needle is its declaration as written, `export function bump(mutates self, by Tally)`.
- `definition-corpus-probe` and the stdlib cases on its source (`definition-crosses-into-the-stdlib`, `definition-crosses-into-a-stdlib-member`, `definition-a-non-file-buffer-reaches-the-stdlib`, `hover-crosses-into-a-stdlib-type`, `hover-a-non-file-buffer-reads-the-stdlib`): `FilePath`, `FilePath.from`, `FilePath.toString` and `print` are the compiler's own, declared in no source, so the cases ask on `PathResolveError` and `isAbsolute`, which `stdlib/system/filepath/FilePath.maxon` declares. `hover-crosses-into-the-stdlib` asks on `sleep` (`stdlib/system/sleep/Sleep.maxon`).
- `hover-docs`: `Array.push` is the compiler's own and has no doc comment, so the case reads the one above `Array.sort`; `definition-refuses-a-raw-surface-field`: `managed` is the view the compiler gives `Array`, and the control is `arr.sort()` in `stdlib/collections/array/Array.maxon`.
- `position-edges`, `a line past the end of the buffer clamps to the buffer end, after the final newline`: its document ends
  with a final newline, which the current language requires, so the end of the buffer is the start of an empty line, where
  no name is, and definition there answers nothing.
- `completion-offers-a-raw-surface-field-to-a-library-tier-reader`: the reader is a function appended to the tier file's own
  text, not a `main` in place of it: a library module that no word reaches is never compiled (`maxon check stdlib` included),
  and a file of only a `main` declares nothing that reaches its module, so the check would type nothing there.
- `definition-crosses-into-a-sibling-past-a-nested-project` is `a nested project refuses the outer one, whose documents
  answer definition from their parse alone`: the nested `.maxproj` refuses the outer project (E2074), which `maxon check`
  parses and resolves no further, so the outer document publishes that refusal on the nested project file, definition
  answers a declaration's own name, and the call into the sibling file answers nothing.
- `diagnostics-project-declared-inputs-probe` and the declared-input family on it (`diagnostics-project-a-declared-input-*`,
  `-an-edited-delegated-project-file-*`, `-an-input-the-delegated-project-file-declares-*`, `-an-undeclared-read-*`,
  `-an-unsettled-run-*`, `-the-inputs-of-the-first-of-two-targets-*`, `-the-inputs-of-the-last-of-two-targets-*`): a build
  names one source root, so the declared input decides which one: `sources.txt` absent or blank gives the root
  `main.maxon` alone, which cannot see `answer.maxon` (E3004), and naming `.` gives the directory, which holds both. The
  delegated projects build `../proj/main.maxon` or `../proj`. Of two targets, the other builds `answer.maxon`, and a
  document is answered from the first target whose root holds it.
- `diagnostics-project-an-untrusted-workspace-does-not-run-the-project-file`: the project file declares the one root `.`.
- `diagnostics-project-granting-workspace-trust-applies-the-listed-sources` is `granting workspace trust applies the root
  the project file describes`: the project file describes the one root `..`,
  which holds both directories, so `main.maxon` calls `shared.sharedAnswer()`; untrusted, the project is its directory
  and `shared` names nothing there (E2004, the code `maxon check` gives it, not E3004).
- `diagnostics-project-a-maxproj-with-several-targets-holds-the-union-of-their-sources` is `a .maxproj with several
  targets answers a document from the project of the root that holds it`: a build names one source root, so there is no
  union. The targets `alpha` and `alphaAgain` describe the root `alpha` and share one project, `beta` describes `beta`,
  and a file no root holds is a program of its own: `alpha/main.maxon` calls `betaAnswer`, which is undefined there
  (E3004, once), `beta/main.maxon` calls it and is clean, and `loose.maxon` beside the project file reads as
  `maxon check loose.maxon` does (E3004). The first-target-in-order rule is held by the declared-input cases of two
  targets.
- `diagnostics-project-a-maxproj-listing-a-sibling-directory-publishes-nothing` is `a .maxproj describing a
  subdirectory makes that directory the project`: a build names one source root, so there is no sibling directory
  to list. The root is `src`: `src/main.maxon` calls `shared.sharedAnswer()`, declared in `src/shared`, and publishes
  nothing, and `beside.maxon` beside the project file is not in the project but a program of its own, where
  `src.shared.sharedAnswer` names nothing (E3004; read as part of the project file's directory it would be E3008).
- `quick-fix-a-buffer-whose-tokens-differ-from-the-saved-file-is-offered-the-repair-of-its-own-text`: the documents under a
  project file wait during its first run, so the case releases the held project file and asks once the first run settles.
- `quick-fix-a-buffer-differing-from-the-saved-file-only-in-a-comment-is-offered-no-repair` keeps its first half, the saved
  text offered its repair: the one check reads the buffer, so every repair is computed against the buffer's own bytes, and
  no buffer is refused a repair for differing from the saved file.
- `diagnostics-project-a-maxproj-declaration-does-not-declare-for-its-project`: a target that describes no build is
  refused, and the documents under a refused project file are cleared, so the target `app` describes the build of `.`;
  `main.maxon` is then in that project, where the call to `app`, which only the project file declares, is undefined (E3004).

## UN-SKIPPED

(none)

## Open

- `hover-capability-a-move-in-one-branch-names-the-line-of-the-move`, `hover-capability-a-moved-isolated-value-says-where`, `hover-capability-a-partial-move-names-the-line-of-the-match`, `hover-capability-a-tied-promise-must-be-drained`, `hover-capability-an-awaited-promise-is-no-longer-tied`: the state of a value at a read is the check's flow state, which the snapshot does not hold (#473).
- `hover-capability-a-may-wait-function-names-its-chain`, `hover-capability-an-inferred-read-only-parameter-lists-its-call-sites`: the chain to a wait and the capabilities call sites pass are facts of the whole program, which the snapshot does not hold (#473).
- `diagnostics-project-a-malformed-version-record-is-an-error-on-the-maxproj`,
  `diagnostics-project-an-older-release-record-lists-breaking-changes-on-the-maxproj`,
  `diagnostics-project-a-build-after-the-maxproj-opened-clears-its-breaking-changes`,
  `diagnostics-project-a-project-opened-through-a-link-lists-the-breaking-changes-of-its-physical-record`: a project file
  keeps no compiler-version record (#413).
- `hover-builtins`, `hover shows math builtin signature and help text` and `hover shows trunc builtin with help text`: a built-in function has no help text to render (#474).
