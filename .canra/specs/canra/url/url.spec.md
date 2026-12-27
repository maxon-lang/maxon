+++
name = "url"
version = "4"
title = "URL Parser and Serializer"
keywords = ["url", "uri", "parsing", "web", "networking"]

[api]
functions = ["parse", "to_string", "resolve"]
types = ["Url", "UrlError"]

[references]
items = [
  { label = "RFC 3986", url = "https://www.rfc-editor.org/rfc/rfc3986.html" },
  { label = "WHATWG URL Standard", url = "https://url.spec.whatwg.org/" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines a URL library with three functions:

- **parse** -- takes a URL string and decomposes it into its component parts (scheme, authority, path, query, fragment).
- **to_string** -- takes a parsed `Url` structure and converts it back into a URL string.
- **resolve** -- resolves a relative reference against a base URL.

Follows RFC 3986 (URI Generic Syntax). This spec covers the generic URI syntax; scheme-specific validation (e.g., HTTP requires a host) is out of scope.

All three functions are strict: input that is not valid under the RFC 3986 grammar (as the Validation Rules section narrows it) is rejected with a `UrlError`, never repaired or guessed at. No function percent-encodes or percent-decodes anything.

**Out of scope:** WHATWG URL living standard (browser-specific parsing), Internationalized Resource Identifiers (IRIs, RFC 3987), URL template expansion (RFC 6570), `application/x-www-form-urlencoded` encoding, punycode / IDNA, scheme-specific validation rules.

## Types

### Url

A parsed URL decomposed into its RFC 3986 components.

```pseudocode
type Url = {
  scheme: String,               // e.g., "https"
  userinfo: String?,            // e.g., "user:pass" (before @)
  host: String?,                // e.g., "example.com" or "192.168.1.1" or "[::1]"
  port: Int?,                   // e.g., 8080
  path: String,                 // e.g., "/a/b/c" (always present, may be empty)
  query: String?,               // e.g., "key=val&k2=v2" (without leading ?)
  fragment: String?,            // e.g., "section1" (without leading #)
}
```

**Language mapping guidance:**

- In languages with option/nullable types, use those for optional fields.
- `scheme` and `path` are always present. `path` may be an empty string for URIs like `mailto:user@host`.
- `host` includes brackets for IPv6 addresses (e.g., `[::1]`).
- Every component is stored exactly as written in the input, percent-encoded triplets included, and no function ever changes a triplet: `parse` does not decode, encode or re-case them (`%41`, `%7e` and `%2f` stay as written) and `to_string` emits them as given. The library performs no percent-encoding normalization at all.
- `userinfo` is `""` (not null) when the input has an `@` with nothing before it (`http://@host/`).
- `port` is an integer from 0 to 65535, or null when absent or empty.

### UrlError

```pseudocode
type UrlError =
  | InvalidScheme(message: String)
  | InvalidHost(message: String)
  | InvalidPort(message: String)
  | InvalidEncoding(message: String)
  | InvalidPath(message: String)
  | EmptyInput
  | RelativeWithoutBase(message: String)
```

Implementations MAY collapse this into a single error type with a code/kind field.

| Variant | Returned when | Returned by |
|---|---|---|
| `EmptyInput` | the input is empty after stripping whitespace | `parse` |
| `InvalidScheme` | the scheme is empty or contains a character outside `ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )` | `parse`, `to_string`, `resolve` (from its reference) |
| `InvalidHost` | the host is malformed: bad IP-literal, bad IPv4-shaped host, a character not allowed in a reg-name, or (`to_string`) userinfo or a port without a host | `parse`, `to_string`, `resolve` |
| `InvalidPort` | the port is not ASCII digits only, or exceeds 65535 (`to_string`: not an integer from 0 to 65535) | `parse`, `to_string`, `resolve` |
| `InvalidEncoding` | a `%` is not followed by two hex digits, in the userinfo, path, query or fragment (in the host it is `InvalidEncoding` for a reg-name but `InvalidHost` inside an IP-literal; in the port it is `InvalidPort`); or a character that is not permitted raw in the userinfo, query or fragment | `parse`, `to_string`, `resolve` |
| `InvalidPath` | a character that is not permitted raw in the path, or (`to_string`) a path that cannot follow the other components | `parse`, `to_string`, `resolve` |
| `RelativeWithoutBase` | the base given to `resolve` has no scheme | `resolve` |

## Validation Rules

These rules decide which variant a malformed input gets. `parse`, `to_string` and `resolve` all apply them, so they are stated once here.

### Character sets

Text is ASCII only. A character is permitted raw (without percent-encoding) in a component only if it appears in that component's set below. Anything else is a violation, including every non-ASCII character, every control character (0x00-0x1F and 0x7F), space, and `"` `<` `>` `\` `^` `` ` `` `{` `|` `}` `[` `]`.

```abnf
unreserved  = ALPHA / DIGIT / "-" / "." / "_" / "~"
sub-delims  = "!" / "$" / "&" / "'" / "(" / ")" / "*" / "+" / "," / ";" / "="
pct-encoded = "%" HEXDIG HEXDIG        ; HEXDIG is 0-9, A-F or a-f; ASCII only
```

| Component | Permitted raw characters, plus pct-encoded | Violation returns |
|---|---|---|
| userinfo | unreserved, sub-delims, `:` | `InvalidEncoding` |
| host (reg-name) | unreserved, sub-delims | `InvalidHost` |
| path | unreserved, sub-delims, `:`, `@`, `/` | `InvalidPath` |
| query, fragment | unreserved, sub-delims, `:`, `@`, `/`, `?` | `InvalidEncoding` |

**scan(text, permitted_set, variant):** examine `text` left to right. At a `%`, the next two characters MUST both be hex digits, else return `InvalidEncoding`, and the three characters are consumed as one triplet. At any other character not in `permitted_set`, return `variant`. The first violation wins.
A malformed triplet is therefore always `InvalidEncoding`, whichever component holds it (the host and path included), and a `%` in the port is `InvalidPort` because the port allows digits only.

### Host

- **IP-literal:** text that starts with `[`. It is valid only if it is `[` + inner + `]` and `inner` matches `IPv6address` or `IPvFuture` below. Neither production contains `%`, so any `%` inside the brackets (including an RFC 6874 zone identifier such as `%25en0`) makes the host `InvalidHost`. This spec does not support zone identifiers, and the malformed-triplet rule does not apply inside brackets.
- **IPv4-shaped host:** a non-bracketed host of exactly four dot-separated labels, each of one or more ASCII digits (`1.2.3.4`, `256.1.1.1`, `01.2.3.4`). It MUST be a valid `IPv4address` (each octet 0-255, no leading zeros except `0` itself), else the host is `InvalidHost`.
  The grammar alone would also read such a string as a reg-name; this spec deliberately rejects it, because RFC 3986 Section 3.2.2 intends a dotted-decimal host to be an IPv4 address. A host with any other shape (`1.2.3.4.5`, `127.1`, `0x7f.0.0.1`) is a plain reg-name and is not interpreted as a number.
- **reg-name:** every other host, scanned against the host row above. The empty host is valid.

```abnf
IPvFuture   = "v" 1*HEXDIG "." 1*( unreserved / sub-delims / ":" )     ; the "v" may be upper case
IPv6address =                            6( h16 ":" ) ls32
            /                       "::" 5( h16 ":" ) ls32
            / [               h16 ] "::" 4( h16 ":" ) ls32
            / [ *1( h16 ":" ) h16 ] "::" 3( h16 ":" ) ls32
            / [ *2( h16 ":" ) h16 ] "::" 2( h16 ":" ) ls32
            / [ *3( h16 ":" ) h16 ] "::"    h16 ":"   ls32
            / [ *4( h16 ":" ) h16 ] "::"              ls32
            / [ *5( h16 ":" ) h16 ] "::"              h16
            / [ *6( h16 ":" ) h16 ] "::"
h16         = 1*4HEXDIG
ls32        = ( h16 ":" h16 ) / IPv4address
IPv4address = dec-octet "." dec-octet "." dec-octet "." dec-octet
dec-octet   = DIGIT / %x31-39 DIGIT / "1" 2DIGIT / "2" %x30-34 DIGIT / "25" %x30-35
```

### Port

The port text is empty or ASCII digits `0`-`9` only (no sign, no space, no other digit script). Leading zeros are allowed (`0080` is 80). The numeric value MUST be compared as a mathematical integer, so a value too large for a machine integer is out of range, not an overflow crash. A value above 65535 is `InvalidPort`; 0 and 65535 are valid. Empty port text (`http://host:/`) means no port.

### Error order

When an input breaks more than one rule, the function returns the error of the first violation in this order, and `parse` examines the input in the same order:

1. `EmptyInput` (after stripping).
2. Scheme (`InvalidScheme`).
3. Userinfo (`InvalidEncoding`).
4. Host (`InvalidHost`; `InvalidEncoding` for a malformed triplet in the host).
5. Port (`InvalidPort`).
6. Path (`InvalidPath` or `InvalidEncoding`).
7. Query (`InvalidEncoding`).
8. Fragment (`InvalidEncoding`).

Inside one component the leftmost violation wins: `/%GG a` is `InvalidEncoding` and `/a %GG` is `InvalidPath`. `to_string` and `resolve` add their own checks to this order, as their algorithms state.

## Functions

### parse

```pseudocode
parse(input: String) -> Url | UrlError
```

Parses a URI string into its component parts per RFC 3986 Section 3.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `input` | String | yes | A URI or URI-reference string |

**Returns:** `Url` on success, `UrlError` on failure.

**Algorithm:**

1. Strip leading and trailing ASCII whitespace: space, tab, LF and CR, and only those four. Any other character (vertical tab, form feed, NBSP, ...) is not stripped and is rejected later as a forbidden character.
2. If the result is empty, return `EmptyInput`.
3. Find the first of `:`, `/`, `?`, `#` in the input. If it is a `:`, the text before it is the scheme: it MUST match `ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )` (so an empty scheme, as in `:x`, and a first character that is not a letter, as in `1a:b`, fail), else return `InvalidScheme`. Lowercase the scheme and advance past the `:`.
   If the first delimiter is anything else, or there is none, there is no scheme: the input is a relative reference and the scheme is the empty string. (This matches the Appendix B decomposition: a `:` after a `/`, `?` or `#` belongs to the path, query or fragment, so `./a:b` and `/a:b` are relative references.)
4. If the remainder starts with `//`, parse the authority component:
   a. The authority is the text up to the first `/`, `?`, `#`, or the end.
   b. If the authority contains `@`, split it at the LAST `@`: the text before is `userinfo` (possibly empty, which gives `""`, not null) and the text after is the host and port. Run `scan(userinfo, userinfo set, InvalidEncoding)`. Because the split is at the last `@`, an earlier `@` stays in the userinfo and is rejected there.
   c. Parse the host. If the host-and-port text starts with `[`, find the first `]` in it (within the authority only); if there is none, return `InvalidHost`. The host is the text through that `]`, brackets included, and its inner text MUST match `IPv6address` or `IPvFuture` (Validation Rules), else `InvalidHost`.
      What follows the `]` MUST be empty or a `:` followed by the port text; anything else is `InvalidHost`. Otherwise the host is the text up to the first `:` (or all of it), the port text is what follows that `:`, and the host is validated as an IPv4-shaped host or a reg-name (Validation Rules).
   d. Parse the port text per the Port rule: empty means no port; otherwise `InvalidPort` unless it is ASCII digits only with a value of at most 65535.
5. The path is the text up to the first `?`, `#`, or the end.
6. If a `?` follows, the query is the text after it up to the first `#` or the end.
7. If a `#` follows, the fragment is all remaining text, so a second `#` stays in the fragment.
8. Validate the path with `scan(path, path set, InvalidPath)`, then the query and then the fragment with `scan(.., query/fragment set, InvalidEncoding)`.
9. Return the `Url`. Percent-encoded triplets are returned exactly as written, not decoded. Errors follow the Error order in Validation Rules: scheme, userinfo, host, port, path, query, fragment.

**RFC 3986 ABNF (relevant excerpts):**

```abnf
URI           = scheme ":" hier-part [ "?" query ] [ "#" fragment ]
hier-part     = "//" authority path-abempty
              / path-absolute
              / path-rootless
              / path-empty
URI-reference = URI / relative-ref
relative-ref  = relative-part [ "?" query ] [ "#" fragment ]
relative-part = "//" authority path-abempty
              / path-absolute
              / path-noscheme
              / path-empty

scheme        = ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )
authority     = [ userinfo "@" ] host [ ":" port ]
userinfo      = *( unreserved / pct-encoded / sub-delims / ":" )
host          = IP-literal / IPv4address / reg-name
port          = *DIGIT

path-abempty  = *( "/" segment )
path-absolute = "/" [ segment-nz *( "/" segment ) ]
path-rootless = segment-nz *( "/" segment )
path-noscheme = segment-nz-nc *( "/" segment )
path-empty    = 0<pchar>

query         = *( pchar / "/" / "?" )
fragment      = *( pchar / "/" / "?" )

pchar         = unreserved / pct-encoded / sub-delims / ":" / "@"
unreserved    = ALPHA / DIGIT / "-" / "." / "_" / "~"
pct-encoded   = "%" HEXDIG HEXDIG
sub-delims    = "!" / "$" / "&" / "'" / "(" / ")"
              / "*" / "+" / "," / ";" / "="
```

### to_string

```pseudocode
to_string(url: Url) -> String | UrlError
```

Formats a `Url` structure back into a conforming URI string per RFC 3986 Section 5.3.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `url` | Url | yes | The parsed URL to convert to a string |

**Returns:** `String` on success, `UrlError` on failure. `to_string` validates its input and never repairs it: it does not percent-encode, decode or otherwise change any component (except lowercasing the scheme). A component holding a character that is not permitted raw is an error, not something to encode. A `Url` returned by `parse` never fails here, and `parse(to_string(url))` equals `url`.

**Validation (run first; the first failure is returned, in this order):**

1. If `scheme` is non-empty and does not match `ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )`, return `InvalidScheme`.
2. If `host` is undefined and `userinfo` or `port` is defined, return `InvalidHost` (an authority needs a host).
3. If `userinfo` is defined, `scan(userinfo, userinfo set, InvalidEncoding)`.
4. If `host` is defined, validate the whole host text: if it starts with `[`, it MUST be `[` + inner + `]` with the `]` as its last character and inner an `IPv6address` or `IPvFuture`, else `InvalidHost`; otherwise it is an IPv4-shaped host or a reg-name per the Validation Rules. A host that contains `:`, `@`, `/`, `?`, `#` or a space is therefore `InvalidHost`.
5. If `port` is defined and is not an integer from 0 to 65535, return `InvalidPort`.
6. `scan(path, path set, InvalidPath)`. Then, in this order: if `host` is defined and `path` is non-empty and does not start with `/`, return `InvalidPath`; if `host` is undefined and `path` starts with `//`, return `InvalidPath` (it would read back as an authority); if `scheme` is empty and `host` is undefined and the text of `path` before its first `/` contains `:`, return `InvalidPath` (it would read back as a scheme).
7. If `query` is defined, `scan(query, query/fragment set, InvalidEncoding)`.
8. If `fragment` is defined, `scan(fragment, query/fragment set, InvalidEncoding)`.

**Algorithm (RFC 3986 Section 5.3 -- Component Recomposition), after validation:**

1. Initialize an empty result string.
2. If `scheme` is non-empty, append the lowercase `scheme` + `":"`.
3. If `host` is defined (authority is present, even if `host` is the empty string), append `"//"`.
   a. If `userinfo` is defined (even if empty), append `userinfo` + `"@"`.
   b. Append `host`.
   c. If `port` is defined, append `":"` + `port` in decimal.
4. Append `path`.
5. If `query` is defined (even if empty), append `"?"` + `query`.
6. If `fragment` is defined (even if empty), append `"#"` + `fragment`.
7. Return the result.

### resolve

```pseudocode
resolve(base: Url, reference: String) -> Url | UrlError
```

Resolves a URI reference against a base URI per RFC 3986 Section 5.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `base` | Url | yes | An absolute base URI (must have a non-empty scheme; its other components are not validated) |
| `reference` | String | yes | A URI or relative reference to resolve |

**Returns:** `Url` on success, `UrlError` on failure.

**Algorithm (RFC 3986 Section 5.2.2):**

1. If `base.scheme` is empty (or null or absent, in a language that can represent that), return `RelativeWithoutBase`. This check comes first, before the reference is looked at, and applies even when the reference is an absolute URI.
2. If the reference is empty after stripping whitespace (space, tab, LF, CR), let `R` be the empty relative reference: scheme `""`, path `""`, and userinfo, host, port, query and fragment all undefined. `resolve` never returns `EmptyInput`. Otherwise parse the reference with `parse()` and let `R` be the result; any `UrlError` from `parse` is returned unchanged (`InvalidScheme`, `InvalidHost`, `InvalidPort`, `InvalidEncoding` or `InvalidPath`, in `parse`'s error order).
3. If `R.scheme` is non-empty (the reference is a URI, not a relative reference):
   a. Set target scheme = `R.scheme`, authority = R's authority, path = `remove_dot_segments(R.path)`, query = `R.query`. Dot segments are removed from an absolute reference's path too (`g:a/./b/../c` gives path `a/c`).
4. Else (relative reference):
   a. If `R.host` is defined (reference has authority):
      - Set target authority = R's authority, path = `remove_dot_segments(R.path)`, query = `R.query`.
   b. Else:
      - If `R.path` is empty:
        - Set target path = `base.path`.
        - If `R.query` is defined, set target query = `R.query`. Else, set target query = `base.query`.
      - Else:
        - If `R.path` starts with `/`, set target path = `remove_dot_segments(R.path)`.
        - Else, merge: set target path = `remove_dot_segments(merge(base, R.path))`.
        - Set target query = `R.query`.
      - Set target authority = base's authority.
   c. Set target scheme = `base.scheme`.
5. Set target fragment = `R.fragment`.
6. Return the target `Url`. The result is not validated again, and `base.scheme` is used exactly as given: it is not lowercased or checked against the scheme grammar (only checked for being non-empty).

An authority is the triple (`userinfo`, `host`, `port`); "has authority" means `host` is defined (an empty-string host counts).

**merge(base, path):** If the base has authority and an empty path, return `"/" + path`. Otherwise, return everything up to and including the last `/` in `base.path`, concatenated with `path`.

**remove_dot_segments(path):** Process the path left to right, removing `.` and `..` segments per RFC 3986 Section 5.2.4:

1. Initialize an output buffer.
2. While the input is non-empty:
   a. If input starts with `../` or `./`, remove that prefix.
   b. If input starts with `/./` or is exactly `/.`, replace with `/`.
   c. If input starts with `/../` or is exactly `/..`, replace that prefix with `/` and remove the last segment from the output buffer. The last segment is the text after the final `/` in the output together with that `/` (so output `/a/b` becomes `/a`, and output `a` becomes empty); if the output is empty, nothing is removed.
   d. If input is `.` or `..`, remove it.
   e. Otherwise, move the first path segment to the output: the text from the start of the input (including its initial `/`, if any) up to but not including the next `/`, or the end of the input.
3. Return the output.

Only the literal segments `.` and `..` count: `%2e%2e`, `...` and `.g` are ordinary segments.

## Behavioral Contracts

### parse()

**MUST:**

1. `parse()` MUST accept all URIs and relative references conforming to the RFC 3986 ABNF grammar (and the Validation Rules, which only narrow it for IPv4-shaped hosts).
2. `parse()` MUST normalize the scheme to lowercase.
3. `parse()` MUST strip leading and trailing space, tab, LF and CR before parsing, and MUST NOT strip any other character.
4. `parse()` MUST return `EmptyInput` for empty strings and whitespace-only strings.
5. `parse()` MUST correctly parse IPv6 addresses enclosed in brackets (e.g., `[::1]`).
6. `parse()` MUST return `InvalidPort` for port values that are non-numeric (anything but ASCII digits) or exceed 65535, and MUST accept 0 and 65535. An empty port (`host:`) MUST give `port` = null.
7. `parse()` MUST return `InvalidEncoding` for malformed percent-encoding (e.g., `%GG`, `%`, `%2`) in the userinfo, reg-name host, path, query or fragment. The carve-outs are `InvalidPort` for a `%` in the port and `InvalidHost` for a `%` inside an IP-literal.
8. `parse()` MUST accept percent-encoded triplets with upper-case or lower-case hex digits (`%2f` and `%2F`) and MUST return them exactly as written, without re-casing.
9. `parse()` MUST return `InvalidScheme` when the text before the first `:` (that precedes any `/`, `?` or `#`) is not a valid scheme.
10. `parse()` MUST return `InvalidHost` for an unterminated or malformed IP-literal (`http://[::1/`, `http://[::1]x/`, `http://[::g]/`), for an IPv4-shaped host that is not a valid IPv4 address (`256.1.1.1`, `01.2.3.4`), and for a reg-name containing a forbidden character.
11. `parse()` MUST NOT accept a raw character outside the Validation Rules' sets: a space, a backslash, a non-ASCII character, a control character, `[`, `]`, `{`, `}`, `|`, `^`, `<`, `>`, a double quote or a backtick in a path (`InvalidPath`) or host (`InvalidHost`); the same in userinfo, query or fragment (`InvalidEncoding`), including a second `#` in the fragment and an `@` in the userinfo. It MUST NOT repair such input by encoding it.
12. `parse()` MUST report the first violation in the Error order (scheme, userinfo, host, port, path, query, fragment; leftmost character within a component).
13. `parse()` MUST NOT decode, encode or re-case any percent-encoded triplet, including one that encodes an unreserved character: `%41`, `%7e`, `%2f` and `%20` stay exactly as written in every component.

**MAY:**

1. `parse()` MAY impose length limits on the input string. No test vector exercises a length limit, so this behaviour is untestable by vector.

### to_string()

**MUST:**

1. `to_string()` MUST produce output conforming to the RFC 3986 ABNF grammar.
2. `to_string()` MUST follow the component recomposition algorithm from RFC 3986 Section 5.3.
3. `to_string()` MUST emit the scheme in lowercase.
4. `to_string()` MUST return the error its Validation steps name, in that order, for a `Url` that cannot form a valid URI: a bad scheme (`InvalidScheme`), userinfo or port without a host (`InvalidHost`), a bad host (`InvalidHost`), a port that is not an integer from 0 to 65535 (`InvalidPort`),
   a path that does not fit (`InvalidPath`), a character not permitted raw in a component (`InvalidHost` in the host, `InvalidPath` in the path, `InvalidEncoding` in the userinfo, query or fragment), and a malformed `%` triplet anywhere (exactly `InvalidEncoding`).
5. `to_string()` MUST NOT percent-encode, decode, re-case or otherwise alter any component (only the scheme is lowercased); it MUST return an error instead of encoding a character that is not permitted raw.
6. `to_string()` MUST NOT emit an authority (`//`) when `host` is undefined, and MUST emit it when `host` is the empty string.

### resolve()

**MUST:**

1. `resolve()` MUST implement the reference resolution algorithm from RFC 3986 Section 5.2.2 (the strict form: a reference with a scheme is never treated as relative, so `http:g` against an `http` base is the URI `http:g`).
2. `resolve()` MUST apply `remove_dot_segments` to the resulting path.
3. `resolve()` MUST return `RelativeWithoutBase` if the base URL has no scheme, before it examines the reference, even when the reference is absolute or invalid.
4. `resolve()` MUST return, unchanged, the `UrlError` that `parse()` gives for a malformed reference.
5. `resolve()` MUST treat an empty or whitespace-only reference as the empty relative reference, so it resolves to the base without its fragment, and MUST NOT return `EmptyInput`.

## Edge Cases

- **Empty host in file URIs.** `file:///path` has an empty (but present) host and a path of `/path`. This is distinct from `file:/path` which has no authority at all.
- **Scheme-like paths.** The string `a:b` is ambiguous -- it could be scheme `a` with path `b`, or a relative path `a:b`. RFC 3986 treats it as a URI with scheme `a`. To refer to a relative path `a:b`, use `./a:b`.
- **Port normalization.** The port `:` with no digits (e.g., `http://host:/path`) is valid per the grammar and means no port is specified: `parse` MUST return `port` = null for it. Port 0 and port 65535 are valid; 65536 is `InvalidPort`; `0080` is port 80.
- **Dot segment removal.** `remove_dot_segments` must handle edge cases: `/../a` resolves to `/a` (cannot go above root), `/a/b/c/./../../g` resolves to `/a/g`, and lone `.` or `..` resolves to empty.
- **No percent-encoding normalization.** `%41` and `A` are equivalent under RFC 3986 Section 6.2.2.2, but this library never normalizes: `/%41` stays `/%41`, `%2f` stays lower case, and `%2e%2e` is an ordinary segment, not `..` (`remove_dot_segments` looks at the literal text only).
- **Userinfo with special characters.** The `@` in userinfo must be percent-encoded if it appears in the user or password (`user%40name@host`). `parse` splits the authority at its last `@`, so `http://a@b@host/` has a raw `@` in its userinfo and is `InvalidEncoding`. An `@` with nothing before it (`http://@host/`) gives `userinfo` = `""`.
- **IPv6 with zone ID.** `[fe80::1%25en0]` contains a zone ID (`%25` = `%`). RFC 6874 defines this extension, but this spec does not support it: any `%` inside brackets is `InvalidHost`.
- **Query encoding.** The query component allows `/` and `?` without percent-encoding. These are not delimiters within the query.
- **Whitespace.** Only space, tab, LF and CR are stripped from the ends of the input. A trailing vertical tab, form feed or NBSP is not stripped and makes the path (or whichever component ends the input) invalid. Whitespace inside the input is never stripped: it is a forbidden character.
- **Forbidden characters are errors, not repairs.** Browsers repair a backslash, a space, or `[` and `]` in a query; this spec rejects them (`http:\\host` is `InvalidPath`, `?a[]=1` is `InvalidEncoding`). The caller percent-encodes first.
- **Control characters.** A control character is forbidden in every component, the userinfo and the fragment included, and in a reference given to `resolve`. One that is kept, a line feed above all, reaches whatever writes the URL into a line of text, such as a header or a log.
- **IPv4-shaped hosts.** `256.1.1.1` and `01.2.3.4` are `InvalidHost`, but `1.2.3.4.5`, `127.1` and `0x7f.0.0.1` are ordinary reg-names; no number is ever parsed out of a host.
- **A colon before the first slash.** `1a:b` is `InvalidScheme` (its text before the colon is not a scheme, and a relative path cannot have a colon in its first segment), while `/a:b`, `?a:b` and `./a:b` are fine. To serialize, a `Url` with no scheme and no host whose path has a colon in its first segment is `InvalidPath`.
- **Empty reference.** `resolve(base, "")` returns the base with its fragment removed (and `"   "` does the same); it never returns `EmptyInput`.
- **Untestable.** Every `UrlError` variant is triggered by at least one vector. The only behaviour left untested is `parse`'s optional input-length limit, because its outcome is implementation-defined. The `to_string` vectors with a non-integer port (a string or a fraction) apply to implementations whose `Url` can hold such a value; an implementation with a strictly typed `port: Int` cannot receive them.
- **A resolved path can start with `//`.** `resolve` does not validate its result: against the base `foo:a/b/c` the reference `/..//x` gives a `Url` with no host and the path `//x`, which `resolve` MUST return as computed and which `to_string` then rejects with `InvalidPath` (it would read back as an authority).
- **Fragment-only references.** `#fragment` resolved against a base replaces only the fragment, preserving scheme, authority, path, and query.
- **Trailing slash significance.** `/a/b/` and `/a/b` are different paths. The trailing slash affects relative reference resolution (merge uses the last `/` to determine the base path).
- **Empty path ambiguity.** When authority is present, the path is always `path-abempty` (may be empty). Without authority, an empty path is `path-empty`. These have the same representation but different grammar productions.

## Implementation Notes

### Parsing Strategy

A single-pass character-by-character scan works well. The key challenge is distinguishing scheme from path in ambiguous cases. The approach in RFC 3986 Appendix B uses a regex:

```
^(([^:/?#]+):)?(//([^/?#]*))?([^?#]*)(\?([^#]*))?(#(.*))?
```

This can guide a hand-written parser: try to match the scheme first, then authority, path, query, fragment in order.

### Percent-Encoding

This library neither encodes nor decodes. It only validates: a `%` must be followed by two hex digits, and every other character must be in the component's permitted set. The permitted raw characters differ by component:

- **Path segment**: unreserved + sub-delims + `:` + `@`
- **Query/Fragment**: unreserved + sub-delims + `:` + `@` + `/` + `?`
- **Userinfo**: unreserved + sub-delims + `:`

Triplets are kept exactly as written, hex case included; compare and copy them as text.

### Host Parsing

Host parsing has three branches: IP-literal (starts with `[`), IPv4 (four dot-separated octets), or reg-name (everything else). A host of exactly four dot-separated all-digit labels is IPv4-shaped and must be a strict IPv4 address (each octet 0-255, no leading zeros); anything else without brackets is a reg-name.
IPv6 validation must follow the `IPv6address` ABNF in Validation Rules: `::` compression at most once, 1-4 hex digits per group, exactly 8 groups when there is no `::`, and at most 7 explicit groups when there is one (the `::` stands for at least one group of zeros),
and the optional IPv4 suffix, which only ends the address, counts as two groups and has no leading zeros (so `1:2:3:4:5:6:7::8` and `1:2:3:4:5:1.2.3.4:6` are invalid). The host is validated before the port, and a bracketed host ends at the first `]` inside the authority, never at a `]` further along the string.

### Common Pitfalls

- Split the authority at the last `@`, not the first, and look for `]` only inside the authority, so `http://[::1/]` is an unterminated literal.
- Parse the port as an arbitrary-size integer or check its digit count first: `:99999999999999999999999` is `InvalidPort`, not an overflow. Accept only ASCII digits; a library integer parser that takes `+80`, ` 80`, `0x50`, `1e3` or non-ASCII digits is too lax.
- Check characters against the sets in Validation Rules; do not rely on a "is this printable" test. `[`, `]`, `\`, `|`, `^`, `{`, `}` and every non-ASCII character are errors in the path, query and fragment.
- A `%` is `InvalidEncoding` even at the very end of the input, inside the host, and after the last character of a component.
- Report errors in the Error order. A common mistake is to validate the whole string for percent-encoding first, which turns `http://host:abc/%GG` into `InvalidEncoding` instead of `InvalidPort`.
- `to_string` validates; it must not call an encoder to make a bad `Url` fit.

### Reference Resolution

The merge and `remove_dot_segments` functions are the trickiest part. Use the pseudocode from RFC 3986 Section 5.2.4 directly. Test thoroughly with the RFC's own examples (Section 5.4).

### Performance

For high-throughput URL parsing (e.g., web crawlers), avoid allocating strings for every component. Instead, store offsets into the original input string and slice out components on demand; since components are never decoded, the slices are the final values.

## References

- [RFC 3986 -- Uniform Resource Identifier (URI): Generic Syntax](https://www.rfc-editor.org/rfc/rfc3986.html) -- the governing specification for URI syntax and reference resolution.
- [RFC 3987 -- Internationalized Resource Identifiers (IRIs)](https://www.rfc-editor.org/rfc/rfc3987.html) -- extends URIs to support Unicode (out of scope for this spec).
- [RFC 6874 -- Representing IPv6 Zone Identifiers in URIs](https://www.rfc-editor.org/rfc/rfc6874.html) -- zone ID extension for IPv6 link-local addresses.
- [WHATWG URL Standard](https://url.spec.whatwg.org/) -- the browser-oriented URL standard (differs from RFC 3986 in several ways).
- [RFC 7230 Section 2.7](https://www.rfc-editor.org/rfc/rfc7230.html#section-2.7) -- HTTP-specific URI requirements.

## Test Vectors

### parse()

```test-vectors
{"id": "parse-001", "function": "parse", "input": {"args": {"input": "https://example.com"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["basic"]}
{"id": "parse-002", "function": "parse", "input": {"args": {"input": "https://example.com/path/to/resource"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/path/to/resource", "query": null, "fragment": null}}, "tags": ["path"]}
{"id": "parse-003", "function": "parse", "input": {"args": {"input": "https://example.com:8080/path?query=value#frag"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": 8080, "path": "/path", "query": "query=value", "fragment": "frag"}}, "tags": ["full"]}
{"id": "parse-004", "function": "parse", "input": {"args": {"input": "ftp://user:pass@ftp.example.com/files"}}, "expected": {"result": {"scheme": "ftp", "userinfo": "user:pass", "host": "ftp.example.com", "port": null, "path": "/files", "query": null, "fragment": null}}, "tags": ["userinfo"]}
{"id": "parse-005", "function": "parse", "input": {"args": {"input": "http://[::1]:8080/path"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[::1]", "port": 8080, "path": "/path", "query": null, "fragment": null}}, "tags": ["ipv6"]}
{"id": "parse-006", "function": "parse", "input": {"args": {"input": "mailto:user@example.com"}}, "expected": {"result": {"scheme": "mailto", "userinfo": null, "host": null, "port": null, "path": "user@example.com", "query": null, "fragment": null}}, "tags": ["opaque"]}
{"id": "parse-007", "function": "parse", "input": {"args": {"input": "urn:isbn:0451450523"}}, "expected": {"result": {"scheme": "urn", "userinfo": null, "host": null, "port": null, "path": "isbn:0451450523", "query": null, "fragment": null}}, "tags": ["opaque"]}
{"id": "parse-008", "function": "parse", "input": {"args": {"input": "HTTP://Example.COM/Path"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "Example.COM", "port": null, "path": "/Path", "query": null, "fragment": null}}, "tags": ["case-normalization"]}
{"id": "parse-009", "function": "parse", "input": {"args": {"input": "https://example.com/path?"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/path", "query": "", "fragment": null}}, "tags": ["empty-query"]}
{"id": "parse-010", "function": "parse", "input": {"args": {"input": "https://example.com/path#"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/path", "query": null, "fragment": ""}}, "tags": ["empty-fragment"]}
{"id": "parse-011", "function": "parse", "input": {"args": {"input": "https://example.com/a%20b"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/a%20b", "query": null, "fragment": null}}, "tags": ["percent-encoding"]}
{"id": "parse-012", "function": "parse", "input": {"args": {"input": "https://example.com:443/"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": 443, "path": "/", "query": null, "fragment": null}}, "tags": ["port"]}
{"id": "parse-013", "function": "parse", "input": {"args": {"input": "file:///home/user/file.txt"}}, "expected": {"result": {"scheme": "file", "userinfo": null, "host": "", "port": null, "path": "/home/user/file.txt", "query": null, "fragment": null}}, "tags": ["file"]}
{"id": "parse-014", "function": "parse", "input": {"args": {"input": "custom+scheme.v2://host/path"}}, "expected": {"result": {"scheme": "custom+scheme.v2", "userinfo": null, "host": "host", "port": null, "path": "/path", "query": null, "fragment": null}}, "tags": ["scheme-chars"]}
{"id": "parse-015", "function": "parse", "input": {"args": {"input": "/relative/path?q=1#f"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "/relative/path", "query": "q=1", "fragment": "f"}}, "tags": ["relative"]}
{"id": "parse-016", "function": "parse", "input": {"args": {"input": "//example.com/path"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": "example.com", "port": null, "path": "/path", "query": null, "fragment": null}}, "tags": ["protocol-relative"]}
{"id": "parse-017", "function": "parse", "input": {"args": {"input": "https://example.com/?a=1&b=2&c=3"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "a=1&b=2&c=3", "fragment": null}}, "tags": ["query"]}
{"id": "parse-018", "function": "parse", "input": {"args": {"input": "http://192.168.1.1:3000/api"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "192.168.1.1", "port": 3000, "path": "/api", "query": null, "fragment": null}}, "tags": ["ipv4"]}
{"id": "parse-019", "function": "parse", "input": {"args": {"input": "https://user@example.com/path"}}, "expected": {"result": {"scheme": "https", "userinfo": "user", "host": "example.com", "port": null, "path": "/path", "query": null, "fragment": null}}, "tags": ["userinfo"]}
{"id": "parse-020", "function": "parse", "input": {"args": {"input": "https://example.com/path?q=hello%20world#sec%2F1"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/path", "query": "q=hello%20world", "fragment": "sec%2F1"}}, "tags": ["percent-encoding"]}
{"id": "parse-021", "function": "parse", "input": {"args": {"input": "https://example.com:65535/"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": 65535, "path": "/", "query": null, "fragment": null}}, "tags": ["port", "limit"]}
{"id": "parse-022", "function": "parse", "input": {"args": {"input": "http://example.com:0/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 0, "path": "/", "query": null, "fragment": null}}, "tags": ["port", "limit"]}
{"id": "parse-023", "function": "parse", "input": {"args": {"input": "http://example.com:/path"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/path", "query": null, "fragment": null}}, "tags": ["port", "empty-port"]}
{"id": "parse-024", "function": "parse", "input": {"args": {"input": "http://example.com:"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["port", "empty-port"]}
{"id": "parse-025", "function": "parse", "input": {"args": {"input": "http://example.com:0080/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 80, "path": "/", "query": null, "fragment": null}}, "tags": ["port", "leading-zeros"]}
{"id": "parse-026", "function": "parse", "input": {"args": {"input": "http://:80/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "", "port": 80, "path": "/", "query": null, "fragment": null}}, "tags": ["empty-host", "port"]}
{"id": "parse-027", "function": "parse", "input": {"args": {"input": "file:/path"}}, "expected": {"result": {"scheme": "file", "userinfo": null, "host": null, "port": null, "path": "/path", "query": null, "fragment": null}}, "tags": ["file", "no-authority"]}
{"id": "parse-028", "function": "parse", "input": {"args": {"input": "a:b"}}, "expected": {"result": {"scheme": "a", "userinfo": null, "host": null, "port": null, "path": "b", "query": null, "fragment": null}}, "tags": ["scheme-like-path"]}
{"id": "parse-029", "function": "parse", "input": {"args": {"input": "./a:b"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "./a:b", "query": null, "fragment": null}}, "tags": ["relative", "scheme-like-path"]}
{"id": "parse-030", "function": "parse", "input": {"args": {"input": "/a:b?c:d#e:f"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "/a:b", "query": "c:d", "fragment": "e:f"}}, "tags": ["relative", "colon"]}
{"id": "parse-031", "function": "parse", "input": {"args": {"input": "?a:b"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "", "query": "a:b", "fragment": null}}, "tags": ["relative", "colon"]}
{"id": "parse-032", "function": "parse", "input": {"args": {"input": "#a:b"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "", "query": null, "fragment": "a:b"}}, "tags": ["relative", "colon"]}
{"id": "parse-033", "function": "parse", "input": {"args": {"input": "//"}}, "expected": {"result": {"scheme": "", "userinfo": null, "host": "", "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["empty-authority"]}
{"id": "parse-034", "function": "parse", "input": {"args": {"input": "http://@example.com/"}}, "expected": {"result": {"scheme": "http", "userinfo": "", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["userinfo", "empty-userinfo"]}
{"id": "parse-035", "function": "parse", "input": {"args": {"input": "http://user:@example.com/"}}, "expected": {"result": {"scheme": "http", "userinfo": "user:", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["userinfo"]}
{"id": "parse-036", "function": "parse", "input": {"args": {"input": "http://:pw@example.com/"}}, "expected": {"result": {"scheme": "http", "userinfo": ":pw", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["userinfo"]}
{"id": "parse-037", "function": "parse", "input": {"args": {"input": "http://user%40name@example.com/"}}, "expected": {"result": {"scheme": "http", "userinfo": "user%40name", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["userinfo", "percent-encoding"]}
{"id": "parse-038", "function": "parse", "input": {"args": {"input": "https://example.com/?a=/b?c"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "a=/b?c", "fragment": null}}, "tags": ["query", "slash-question"]}
{"id": "parse-039", "function": "parse", "input": {"args": {"input": " \t\r\nhttps://example.com/\n\t "}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["whitespace", "strip"]}
{"id": "parse-040", "function": "parse", "input": {"args": {"input": "mailto:"}}, "expected": {"result": {"scheme": "mailto", "userinfo": null, "host": null, "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["empty-path"]}
{"id": "parse-041", "function": "parse", "input": {"args": {"input": "http://[2001:db8::7]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[2001:db8::7]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6"]}
{"id": "parse-042", "function": "parse", "input": {"args": {"input": "http://[::ffff:192.0.2.128]:80/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[::ffff:192.0.2.128]", "port": 80, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "ipv4-suffix"]}
{"id": "parse-043", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:7:8]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[1:2:3:4:5:6:7:8]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "limit"]}
{"id": "parse-044", "function": "parse", "input": {"args": {"input": "http://[::]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[::]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6"]}
{"id": "parse-045", "function": "parse", "input": {"args": {"input": "http://[FFFF::1]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[FFFF::1]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "uppercase"]}
{"id": "parse-046", "function": "parse", "input": {"args": {"input": "http://[v1.fe80::a+en1]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[v1.fe80::a+en1]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipvfuture"]}
{"id": "parse-047", "function": "parse", "input": {"args": {"input": "http://[::1]:/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[::1]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "empty-port"]}
{"id": "parse-048", "function": "parse", "input": {"args": {"input": "http://255.255.255.255/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "255.255.255.255", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv4", "limit"]}
{"id": "parse-049", "function": "parse", "input": {"args": {"input": "http://0.0.0.0/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "0.0.0.0", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv4"]}
{"id": "parse-050", "function": "parse", "input": {"args": {"input": "http://1.2.3.4.5/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "1.2.3.4.5", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "not-ipv4"]}
{"id": "parse-051", "function": "parse", "input": {"args": {"input": "http://127.1/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "127.1", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "not-ipv4"]}
{"id": "parse-052", "function": "parse", "input": {"args": {"input": "http://0x7f.0.0.1/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "0x7f.0.0.1", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "not-ipv4"]}
{"id": "parse-053", "function": "parse", "input": {"args": {"input": "http://sub!$&'()*+,;=.example/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "sub!$&'()*+,;=.example", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "sub-delims"]}
{"id": "parse-054", "function": "parse", "input": {"args": {"input": "http://ex%20ample.com/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "ex%20ample.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "percent-encoding"]}
{"id": "parse-055", "function": "parse", "input": {"args": {"input": "http://example.com./"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com.", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "trailing-dot"]}
{"id": "parse-056", "function": "parse", "input": {"args": {"input": "https://example.com/a:b@c!$&'()*+,;=-._~/%2F"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/a:b@c!$&'()*+,;=-._~/%2F", "query": null, "fragment": null}}, "tags": ["path", "pchar"]}
{"id": "parse-057", "function": "parse", "input": {"args": {"input": "https://example.com/#a/b?c:d@e"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": "a/b?c:d@e"}}, "tags": ["fragment", "slash-question"]}
{"id": "parse-058", "function": "parse", "input": {"args": {"input": "foo:/a//b"}}, "expected": {"result": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "/a//b", "query": null, "fragment": null}}, "tags": ["path", "empty-segment"]}
{"id": "parse-059", "function": "parse", "input": {"args": {"input": "http://example.com//a"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "//a", "query": null, "fragment": null}}, "tags": ["path", "empty-segment"]}
{"id": "parse-060", "function": "parse", "input": {"args": {"input": "https://example.com/a%2fb?q=%2f#%2f"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/a%2fb", "query": "q=%2f", "fragment": "%2f"}}, "tags": ["percent-encoding", "lowercase-hex"]}
{"id": "parse-061", "function": "parse", "input": {"args": {"input": "http://us%2fer@ex%2fample.com/"}}, "expected": {"result": {"scheme": "http", "userinfo": "us%2fer", "host": "ex%2fample.com", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["percent-encoding", "lowercase-hex"]}
{"id": "parse-062", "function": "parse", "input": {"args": {"input": "https://example.com/%41%7e"}}, "expected": {"result": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/%41%7e", "query": null, "fragment": null}}, "tags": ["percent-encoding", "unreserved-kept"]}
{"id": "parse-063", "function": "parse", "input": {"args": {"input": "http://example.com:0000/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 0, "path": "/", "query": null, "fragment": null}}, "tags": ["port", "leading-zeros", "limit"]}
{"id": "parse-064", "function": "parse", "input": {"args": {"input": "http://example.com:065535/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 65535, "path": "/", "query": null, "fragment": null}}, "tags": ["port", "leading-zeros", "limit"]}
{"id": "parse-065", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:7::]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[1:2:3:4:5:6:7::]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "compression"]}
{"id": "parse-066", "function": "parse", "input": {"args": {"input": "http://[::1:2:3:4:5:6:7]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[::1:2:3:4:5:6:7]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "compression"]}
{"id": "parse-067", "function": "parse", "input": {"args": {"input": "http://[1::]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[1::]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "compression"]}
{"id": "parse-068", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:1.2.3.4]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[1:2:3:4:5:6:1.2.3.4]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipv6", "ipv4-suffix"]}
{"id": "parse-069", "function": "parse", "input": {"args": {"input": "http://[V1.a]/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "[V1.a]", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["ipvfuture", "uppercase"]}
{"id": "parse-070", "function": "parse", "input": {"args": {"input": "http://example.com?q=1"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "", "query": "q=1", "fragment": null}}, "tags": ["authority-end", "query"]}
{"id": "parse-071", "function": "parse", "input": {"args": {"input": "http://example.com#f"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "", "query": null, "fragment": "f"}}, "tags": ["authority-end", "fragment"]}
{"id": "parse-072", "function": "parse", "input": {"args": {"input": "http://example.com:80?q"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 80, "path": "", "query": "q", "fragment": null}}, "tags": ["authority-end", "port", "query"]}
{"id": "parse-073", "function": "parse", "input": {"args": {"input": "http://u@/"}}, "expected": {"result": {"scheme": "http", "userinfo": "u", "host": "", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["userinfo", "empty-host"]}
{"id": "parse-074", "function": "parse", "input": {"args": {"input": "a-b://h/"}}, "expected": {"result": {"scheme": "a-b", "userinfo": null, "host": "h", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["scheme-chars", "hyphen"]}
{"id": "parse-075", "function": "parse", "input": {"args": {"input": "http://1..2.3/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "1..2.3", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["reg-name", "not-ipv4", "empty-label"]}
```

```test-vectors
{"id": "parse-err-001", "function": "parse", "input": {"args": {"input": ""}}, "expected": {"error": "EmptyInput"}, "tags": ["empty"]}
{"id": "parse-err-002", "function": "parse", "input": {"args": {"input": "   "}}, "expected": {"error": "EmptyInput"}, "tags": ["empty"]}
{"id": "parse-err-003", "function": "parse", "input": {"args": {"input": "https://example.com:99999/path"}}, "expected": {"error": "InvalidPort"}, "tags": ["port-overflow"]}
{"id": "parse-err-004", "function": "parse", "input": {"args": {"input": "https://example.com:abc/path"}}, "expected": {"error": "InvalidPort"}, "tags": ["non-numeric-port"]}
{"id": "parse-err-005", "function": "parse", "input": {"args": {"input": "https://example.com/path%GG"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["bad-percent"]}
{"id": "parse-err-006", "function": "parse", "input": {"args": {"input": "https://example.com/path%2"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["truncated-percent"]}
{"id": "parse-err-007", "function": "parse", "input": {"args": {"input": "://missing-scheme"}}, "expected": {"error": "InvalidScheme"}, "tags": ["no-scheme"]}
{"id": "parse-err-008", "function": "parse", "input": {"args": {"input": "1http://example.com"}}, "expected": {"error": "InvalidScheme"}, "tags": ["digit-scheme"]}
{"id": "parse-err-009", "function": "parse", "input": {"args": {"input": "\t\r\n "}}, "expected": {"error": "EmptyInput"}, "tags": ["empty", "whitespace"]}
{"id": "parse-err-010", "function": "parse", "input": {"args": {"input": "\n"}}, "expected": {"error": "EmptyInput"}, "tags": ["empty", "whitespace"]}
{"id": "parse-err-011", "function": "parse", "input": {"args": {"input": ":foo"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "empty-scheme"]}
{"id": "parse-err-012", "function": "parse", "input": {"args": {"input": ":"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "empty-scheme"]}
{"id": "parse-err-013", "function": "parse", "input": {"args": {"input": "ht tp://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "space"]}
{"id": "parse-err-014", "function": "parse", "input": {"args": {"input": "ht\ttp://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "whitespace"]}
{"id": "parse-err-015", "function": "parse", "input": {"args": {"input": "ht_tp://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "underscore"]}
{"id": "parse-err-016", "function": "parse", "input": {"args": {"input": "ht!tp://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "sub-delim"]}
{"id": "parse-err-017", "function": "parse", "input": {"args": {"input": "-http://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "leading-hyphen"]}
{"id": "parse-err-018", "function": "parse", "input": {"args": {"input": "+http://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "leading-plus"]}
{"id": "parse-err-019", "function": "parse", "input": {"args": {"input": ".http://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "leading-dot"]}
{"id": "parse-err-020", "function": "parse", "input": {"args": {"input": "h\u00e9llo://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "non-ascii"]}
{"id": "parse-err-021", "function": "parse", "input": {"args": {"input": "1a:b"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "digit-first"]}
{"id": "parse-err-022", "function": "parse", "input": {"args": {"input": "http://[::1/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "unterminated"]}
{"id": "parse-err-023", "function": "parse", "input": {"args": {"input": "http://[::1"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "unterminated"]}
{"id": "parse-err-024", "function": "parse", "input": {"args": {"input": "//[::1/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "unterminated", "relative"]}
{"id": "parse-err-025", "function": "parse", "input": {"args": {"input": "http://[::1]x/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "trailing-junk"]}
{"id": "parse-err-026", "function": "parse", "input": {"args": {"input": "http://[::1]]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "trailing-junk"]}
{"id": "parse-err-027", "function": "parse", "input": {"args": {"input": "http://[::1]80/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "trailing-junk", "missing-colon"]}
{"id": "parse-err-028", "function": "parse", "input": {"args": {"input": "http://[]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "empty-literal"]}
{"id": "parse-err-029", "function": "parse", "input": {"args": {"input": "http://[::g]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "bad-hex"]}
{"id": "parse-err-030", "function": "parse", "input": {"args": {"input": "http://[:::1]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "triple-colon"]}
{"id": "parse-err-031", "function": "parse", "input": {"args": {"input": "http://[1::2::3]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "double-compression"]}
{"id": "parse-err-032", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:7]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "too-few-groups", "limit"]}
{"id": "parse-err-033", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:7:8:9]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "too-many-groups", "limit"]}
{"id": "parse-err-034", "function": "parse", "input": {"args": {"input": "http://[12345::1]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "group-too-long", "limit"]}
{"id": "parse-err-035", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:7:]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "trailing-colon"]}
{"id": "parse-err-036", "function": "parse", "input": {"args": {"input": "http://[::256.1.1.1]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "ipv4-suffix"]}
{"id": "parse-err-037", "function": "parse", "input": {"args": {"input": "http://[::1.2.3]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "ipv4-suffix"]}
{"id": "parse-err-038", "function": "parse", "input": {"args": {"input": "http://[v1.]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipvfuture", "empty-data"]}
{"id": "parse-err-039", "function": "parse", "input": {"args": {"input": "http://[vG.x]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipvfuture", "bad-version"]}
{"id": "parse-err-040", "function": "parse", "input": {"args": {"input": "http://[v.x]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipvfuture", "no-version"]}
{"id": "parse-err-041", "function": "parse", "input": {"args": {"input": "http://ex ample.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "space"]}
{"id": "parse-err-042", "function": "parse", "input": {"args": {"input": "http://ex\u00e4mple.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "non-ascii"]}
{"id": "parse-err-043", "function": "parse", "input": {"args": {"input": "http://exa<mple.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "forbidden-char"]}
{"id": "parse-err-044", "function": "parse", "input": {"args": {"input": "http://exa\"mple.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "forbidden-char"]}
{"id": "parse-err-045", "function": "parse", "input": {"args": {"input": "http://exa{mple}.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "forbidden-char"]}
{"id": "parse-err-046", "function": "parse", "input": {"args": {"input": "http://exa\\mple.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "backslash"]}
{"id": "parse-err-047", "function": "parse", "input": {"args": {"input": "http://ex[ample.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "bracket"]}
{"id": "parse-err-048", "function": "parse", "input": {"args": {"input": "http://example].com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "bracket"]}
{"id": "parse-err-049", "function": "parse", "input": {"args": {"input": "http://exa\u0001mple.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "control-char"]}
{"id": "parse-err-050", "function": "parse", "input": {"args": {"input": "http://exa\tmple.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "whitespace"]}
{"id": "parse-err-051", "function": "parse", "input": {"args": {"input": "//ex ample.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "space", "relative"]}
{"id": "parse-err-052", "function": "parse", "input": {"args": {"input": "http://256.1.1.1/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "octet-range", "limit"]}
{"id": "parse-err-053", "function": "parse", "input": {"args": {"input": "http://1.2.3.256/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "octet-range", "limit"]}
{"id": "parse-err-054", "function": "parse", "input": {"args": {"input": "http://01.2.3.4/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "leading-zero"]}
{"id": "parse-err-055", "function": "parse", "input": {"args": {"input": "http://1.2.3.04/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "leading-zero"]}
{"id": "parse-err-056", "function": "parse", "input": {"args": {"input": "https://example.com:65536/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "limit"]}
{"id": "parse-err-057", "function": "parse", "input": {"args": {"input": "https://example.com:99999999999999999999999/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "overflow"]}
{"id": "parse-err-058", "function": "parse", "input": {"args": {"input": "https://example.com:-1/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "negative"]}
{"id": "parse-err-059", "function": "parse", "input": {"args": {"input": "https://example.com:+80/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "sign"]}
{"id": "parse-err-060", "function": "parse", "input": {"args": {"input": "https://example.com:80a/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "non-numeric"]}
{"id": "parse-err-061", "function": "parse", "input": {"args": {"input": "https://example.com:0x50/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "non-numeric"]}
{"id": "parse-err-062", "function": "parse", "input": {"args": {"input": "https://example.com:1e3/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "non-numeric"]}
{"id": "parse-err-063", "function": "parse", "input": {"args": {"input": "https://example.com: 80/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "space"]}
{"id": "parse-err-064", "function": "parse", "input": {"args": {"input": "https://example.com:8 0/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "space"]}
{"id": "parse-err-065", "function": "parse", "input": {"args": {"input": "https://example.com:80:80/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "double-colon"]}
{"id": "parse-err-066", "function": "parse", "input": {"args": {"input": "https://example.com:%38%30/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "percent-encoding"]}
{"id": "parse-err-067", "function": "parse", "input": {"args": {"input": "https://example.com:\u0663\u0660/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "non-ascii-digits"]}
{"id": "parse-err-068", "function": "parse", "input": {"args": {"input": "http://[::1]:abc/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "ipv6"]}
{"id": "parse-err-069", "function": "parse", "input": {"args": {"input": "http://[::1]:65536/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "ipv6", "limit"]}
{"id": "parse-err-070", "function": "parse", "input": {"args": {"input": "//example.com:99999/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "relative"]}
{"id": "parse-err-071", "function": "parse", "input": {"args": {"input": "http://::1/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "unbracketed-ipv6"]}
{"id": "parse-err-072", "function": "parse", "input": {"args": {"input": "http://2001:db8::1/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "unbracketed-ipv6"]}
{"id": "parse-err-073", "function": "parse", "input": {"args": {"input": "https://example.com/%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "trailing-percent"]}
{"id": "parse-err-074", "function": "parse", "input": {"args": {"input": "https://example.com/%4"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "truncated"]}
{"id": "parse-err-075", "function": "parse", "input": {"args": {"input": "https://example.com/%G1"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "bad-hex"]}
{"id": "parse-err-076", "function": "parse", "input": {"args": {"input": "https://example.com/%1G"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "bad-hex"]}
{"id": "parse-err-077", "function": "parse", "input": {"args": {"input": "https://example.com/a%/b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "mid-path"]}
{"id": "parse-err-078", "function": "parse", "input": {"args": {"input": "https://example.com/%%41"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "double-percent"]}
{"id": "parse-err-079", "function": "parse", "input": {"args": {"input": "https://example.com/?q=%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "query"]}
{"id": "parse-err-080", "function": "parse", "input": {"args": {"input": "https://example.com/?q=%zz"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "query"]}
{"id": "parse-err-081", "function": "parse", "input": {"args": {"input": "https://example.com/#%2"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "fragment"]}
{"id": "parse-err-082", "function": "parse", "input": {"args": {"input": "https://example.com/#%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "fragment"]}
{"id": "parse-err-083", "function": "parse", "input": {"args": {"input": "https://us%er@example.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "userinfo"]}
{"id": "parse-err-084", "function": "parse", "input": {"args": {"input": "https://ex%GGample.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "host"]}
{"id": "parse-err-085", "function": "parse", "input": {"args": {"input": "https://example.com%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "host", "trailing-percent"]}
{"id": "parse-err-086", "function": "parse", "input": {"args": {"input": "%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "relative"]}
{"id": "parse-err-087", "function": "parse", "input": {"args": {"input": "g%GG"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "relative"]}
{"id": "parse-err-088", "function": "parse", "input": {"args": {"input": "http://us er@example.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "space"]}
{"id": "parse-err-089", "function": "parse", "input": {"args": {"input": "http://us<er@example.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "forbidden-char"]}
{"id": "parse-err-090", "function": "parse", "input": {"args": {"input": "http://us[er@example.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "bracket"]}
{"id": "parse-err-091", "function": "parse", "input": {"args": {"input": "http://a@b@example.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "at-sign"]}
{"id": "parse-err-092", "function": "parse", "input": {"args": {"input": "http://example.com\\@evil.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "backslash"]}
{"id": "parse-err-093", "function": "parse", "input": {"args": {"input": "https://example.com/?a b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "space"]}
{"id": "parse-err-094", "function": "parse", "input": {"args": {"input": "https://example.com/?a[]=1"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "bracket"]}
{"id": "parse-err-095", "function": "parse", "input": {"args": {"input": "https://example.com/?a\"b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "forbidden-char"]}
{"id": "parse-err-096", "function": "parse", "input": {"args": {"input": "https://example.com/?a{b}"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "forbidden-char"]}
{"id": "parse-err-097", "function": "parse", "input": {"args": {"input": "https://example.com/?a\\b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "backslash"]}
{"id": "parse-err-098", "function": "parse", "input": {"args": {"input": "https://example.com/?a\u00e9"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "non-ascii"]}
{"id": "parse-err-099", "function": "parse", "input": {"args": {"input": "https://example.com/#a b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "space"]}
{"id": "parse-err-100", "function": "parse", "input": {"args": {"input": "https://example.com/#a#b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "second-hash"]}
{"id": "parse-err-101", "function": "parse", "input": {"args": {"input": "https://example.com/#a[b]"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "bracket"]}
{"id": "parse-err-102", "function": "parse", "input": {"args": {"input": "https://example.com/?q#a b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "space"]}
{"id": "parse-err-103", "function": "parse", "input": {"args": {"input": "https://example.com/a b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "space"]}
{"id": "parse-err-104", "function": "parse", "input": {"args": {"input": "https://example.com/a\"b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "parse-err-105", "function": "parse", "input": {"args": {"input": "https://example.com/a<b>"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "parse-err-106", "function": "parse", "input": {"args": {"input": "https://example.com/a{b}"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "parse-err-107", "function": "parse", "input": {"args": {"input": "https://example.com/a|b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "parse-err-108", "function": "parse", "input": {"args": {"input": "https://example.com/a^b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "parse-err-109", "function": "parse", "input": {"args": {"input": "https://example.com/a`b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "parse-err-110", "function": "parse", "input": {"args": {"input": "https://example.com/a\\b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "backslash"]}
{"id": "parse-err-111", "function": "parse", "input": {"args": {"input": "https://example.com/a[1]"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "bracket"]}
{"id": "parse-err-112", "function": "parse", "input": {"args": {"input": "https://example.com/a\u00e9b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "non-ascii"]}
{"id": "parse-err-113", "function": "parse", "input": {"args": {"input": "https://example.com/a\u0001b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "control-char"]}
{"id": "parse-err-114", "function": "parse", "input": {"args": {"input": "https://example.com/a\u007fb"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "control-char"]}
{"id": "parse-err-115", "function": "parse", "input": {"args": {"input": "https://example.com/a\nb"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "whitespace"]}
{"id": "parse-err-116", "function": "parse", "input": {"args": {"input": "https://example.com/a\tb"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "whitespace"]}
{"id": "parse-err-117", "function": "parse", "input": {"args": {"input": "https://example.com/\u000b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "not-stripped", "whitespace"]}
{"id": "parse-err-118", "function": "parse", "input": {"args": {"input": "https://example.com/\u00a0"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "not-stripped", "non-ascii"]}
{"id": "parse-err-119", "function": "parse", "input": {"args": {"input": "\u000b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "not-stripped", "whitespace"]}
{"id": "parse-err-120", "function": "parse", "input": {"args": {"input": "http:\\\\example.com"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "backslash"]}
{"id": "parse-err-121", "function": "parse", "input": {"args": {"input": "file:///C:\\dir\\file"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "backslash"]}
{"id": "parse-err-122", "function": "parse", "input": {"args": {"input": "a b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "space", "relative"]}
{"id": "parse-err-123", "function": "parse", "input": {"args": {"input": "1http://[::1/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "precedence", "scheme-before-host"]}
{"id": "parse-err-124", "function": "parse", "input": {"args": {"input": "http://us er@[::1/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "precedence", "userinfo-before-host"]}
{"id": "parse-err-125", "function": "parse", "input": {"args": {"input": "http://ex ample.com:abc/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "precedence", "host-before-port"]}
{"id": "parse-err-126", "function": "parse", "input": {"args": {"input": "http://example.com:abc/a b"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "precedence", "port-before-path"]}
{"id": "parse-err-127", "function": "parse", "input": {"args": {"input": "http://example.com:99999/%GG"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "precedence", "port-before-encoding"]}
{"id": "parse-err-128", "function": "parse", "input": {"args": {"input": "http://example.com/a b?q=%GG"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "precedence", "path-before-query"]}
{"id": "parse-err-129", "function": "parse", "input": {"args": {"input": "http://example.com/%GG a"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "precedence", "leftmost"]}
{"id": "parse-err-130", "function": "parse", "input": {"args": {"input": "http://example.com/a %GG"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "precedence", "leftmost"]}
{"id": "parse-err-131", "function": "parse", "input": {"args": {"input": "http://ex%GG ample.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "precedence", "leftmost"]}
{"id": "parse-err-132", "function": "parse", "input": {"args": {"input": "http://ex ample%GG.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "precedence", "leftmost"]}
{"id": "parse-err-133", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:6:7::8]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "too-many-groups"]}
{"id": "parse-err-134", "function": "parse", "input": {"args": {"input": "http://[::01.2.3.4]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "ipv4-suffix", "leading-zero"]}
{"id": "parse-err-135", "function": "parse", "input": {"args": {"input": "http://[1:2:3:4:5:1.2.3.4:6]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "ipv4-suffix"]}
{"id": "parse-err-136", "function": "parse", "input": {"args": {"input": "http://[v1x]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipvfuture", "no-dot"]}
{"id": "parse-err-137", "function": "parse", "input": {"args": {"input": "http://[v1.x y]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipvfuture", "space"]}
{"id": "parse-err-138", "function": "parse", "input": {"args": {"input": "http://[v1.%41]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipvfuture", "percent"]}
{"id": "parse-err-139", "function": "parse", "input": {"args": {"input": "http://[fe80::1%25en0]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "zone-id", "percent"]}
{"id": "parse-err-140", "function": "parse", "input": {"args": {"input": "http://[fe80::1%en0]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "zone-id", "percent"]}
{"id": "parse-err-141", "function": "parse", "input": {"args": {"input": "http://[::1%]/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "percent"]}
{"id": "parse-err-142", "function": "parse", "input": {"args": {"input": "http://1.256.1.1/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "octet-range"]}
{"id": "parse-err-143", "function": "parse", "input": {"args": {"input": "http://1.2.3.300/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "octet-range"]}
{"id": "parse-err-144", "function": "parse", "input": {"args": {"input": "http://1.2.3.0001/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "leading-zero"]}
{"id": "parse-err-145", "function": "parse", "input": {"args": {"input": "http://example.com:000065536/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "limit", "leading-zeros"]}
{"id": "parse-err-146", "function": "parse", "input": {"args": {"input": "https://example.com/a[b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "bracket"]}
{"id": "parse-err-147", "function": "parse", "input": {"args": {"input": "https://example.com/a]b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "bracket"]}
{"id": "parse-err-148", "function": "parse", "input": {"args": {"input": "https://example.com/?a[b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "bracket"]}
{"id": "parse-err-149", "function": "parse", "input": {"args": {"input": "https://example.com/?a]b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "bracket"]}
{"id": "parse-err-150", "function": "parse", "input": {"args": {"input": "https://example.com/?a\u0000b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "control-char"]}
{"id": "parse-err-151", "function": "parse", "input": {"args": {"input": "http://us\u00e9r@example.com/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "non-ascii"]}
{"id": "parse-err-152", "function": "parse", "input": {"args": {"input": "http://[::1]:80]/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "ipv6", "second-bracket"]}
{"id": "parse-err-153", "function": "parse", "input": {"args": {"input": "http://example.com\u00a0"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "not-stripped", "non-ascii"]}
{"id": "parse-err-154", "function": "parse", "input": {"args": {"input": "\u00a0http://example.com/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme", "not-stripped", "non-ascii"]}
{"id": "parse-err-155", "function": "parse", "input": {"args": {"input": "http://a.test/b#x\u0001y"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "control-byte"]}
{"id": "parse-err-156", "function": "parse", "input": {"args": {"input": "http://a.test/b#x\ny"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "control-byte"]}
{"id": "parse-err-157", "function": "parse", "input": {"args": {"input": "http://u\u0001v@a.test/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "control-byte"]}
{"id": "parse-err-158", "function": "parse", "input": {"args": {"input": "http://u\nv@a.test/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "control-byte"]}
```

### to_string()

```test-vectors
{"id": "ser-001", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/path", "query": null, "fragment": null}}}, "expected": {"result": "https://example.com/path"}, "tags": ["basic"]}
{"id": "ser-002", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": 8080, "path": "/", "query": "q=1", "fragment": "top"}}}, "expected": {"result": "https://example.com:8080/?q=1#top"}, "tags": ["full"]}
{"id": "ser-003", "function": "to_string", "input": {"args": {"url": {"scheme": "ftp", "userinfo": "user:pass", "host": "ftp.example.com", "port": null, "path": "/files", "query": null, "fragment": null}}}, "expected": {"result": "ftp://user:pass@ftp.example.com/files"}, "tags": ["userinfo"]}
{"id": "ser-004", "function": "to_string", "input": {"args": {"url": {"scheme": "mailto", "userinfo": null, "host": null, "port": null, "path": "user@example.com", "query": null, "fragment": null}}}, "expected": {"result": "mailto:user@example.com"}, "tags": ["opaque"]}
{"id": "ser-005", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[::1]", "port": 8080, "path": "/path", "query": null, "fragment": null}}}, "expected": {"result": "http://[::1]:8080/path"}, "tags": ["ipv6"]}
{"id": "ser-006", "function": "to_string", "input": {"args": {"url": {"scheme": "file", "userinfo": null, "host": "", "port": null, "path": "/home/user/file.txt", "query": null, "fragment": null}}}, "expected": {"result": "file:///home/user/file.txt"}, "tags": ["file"]}
{"id": "ser-007", "function": "to_string", "input": {"args": {"url": {"scheme": "HTTP", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "http://example.com/"}, "tags": ["scheme-lowercase"]}
{"id": "ser-008", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": "q", "fragment": "f"}}}, "expected": {"result": "a/b?q#f"}, "tags": ["relative"]}
{"id": "ser-009", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": "example.com", "port": null, "path": "/p", "query": null, "fragment": null}}}, "expected": {"result": "//example.com/p"}, "tags": ["scheme-relative"]}
{"id": "ser-010", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "http://@example.com/"}, "tags": ["userinfo", "empty-userinfo"]}
{"id": "ser-011", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "", "port": 80, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "http://:80/"}, "tags": ["empty-host", "port"]}
{"id": "ser-012", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "", "query": null, "fragment": null}}}, "expected": {"result": "https://example.com"}, "tags": ["empty-path"]}
{"id": "ser-013", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/p", "query": "", "fragment": ""}}}, "expected": {"result": "https://example.com/p?#"}, "tags": ["empty-query", "empty-fragment"]}
{"id": "ser-014", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": 0, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://example.com:0/"}, "tags": ["port", "limit"]}
{"id": "ser-015", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": 65535, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://example.com:65535/"}, "tags": ["port", "limit"]}
{"id": "ser-016", "function": "to_string", "input": {"args": {"url": {"scheme": "file", "userinfo": null, "host": null, "port": null, "path": "/p", "query": null, "fragment": null}}}, "expected": {"result": "file:/p"}, "tags": ["file", "no-authority"]}
{"id": "ser-017", "function": "to_string", "input": {"args": {"url": {"scheme": "mailto", "userinfo": null, "host": null, "port": null, "path": "", "query": null, "fragment": null}}}, "expected": {"result": "mailto:"}, "tags": ["empty-path"]}
{"id": "ser-018", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "./a:b", "query": null, "fragment": null}}}, "expected": {"result": "./a:b"}, "tags": ["scheme-like-path"]}
{"id": "ser-019", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "/a:b", "query": null, "fragment": null}}}, "expected": {"result": "/a:b"}, "tags": ["scheme-like-path"]}
{"id": "ser-020", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b:c", "query": null, "fragment": null}}}, "expected": {"result": "a/b:c"}, "tags": ["scheme-like-path"]}
{"id": "ser-021", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "//x", "query": null, "fragment": null}}}, "expected": {"result": "https://example.com//x"}, "tags": ["path", "empty-segment"]}
{"id": "ser-022", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/a%2Fb", "query": "q=%26", "fragment": "f%23"}}}, "expected": {"result": "https://example.com/a%2Fb?q=%26#f%23"}, "tags": ["percent-encoding"]}
{"id": "ser-023", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "", "query": null, "fragment": null}}}, "expected": {"result": ""}, "tags": ["empty"]}
{"id": "ser-024", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "255.255.255.255", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://255.255.255.255/"}, "tags": ["ipv4", "limit"]}
{"id": "ser-025", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "[2001:db8::7]", "port": 443, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://[2001:db8::7]:443/"}, "tags": ["ipv6"]}
{"id": "ser-026", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "[v1.fe80::a+en1]", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://[v1.fe80::a+en1]/"}, "tags": ["ipvfuture"]}
{"id": "ser-027", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "1.2.3.4.5", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://1.2.3.4.5/"}, "tags": ["reg-name", "not-ipv4"]}
{"id": "ser-028", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": "user%40name", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://user%40name@example.com/"}, "tags": ["userinfo", "percent-encoding"]}
{"id": "ser-029", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "a=/b?c", "fragment": "x/y?z:@"}}}, "expected": {"result": "https://example.com/?a=/b?c#x/y?z:@"}, "tags": ["query", "fragment", "slash-question"]}
{"id": "ser-030", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/a%2fb", "query": "q=%2f", "fragment": "f%2f"}}}, "expected": {"result": "https://example.com/a%2fb?q=%2f#f%2f"}, "tags": ["percent-encoding", "lowercase-hex"]}
{"id": "ser-031", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "example.com", "port": null, "path": "/%41%7e", "query": null, "fragment": null}}}, "expected": {"result": "https://example.com/%41%7e"}, "tags": ["percent-encoding", "unreserved-kept"]}
{"id": "ser-032", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "ex%2fample.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://ex%2fample.com/"}, "tags": ["percent-encoding", "lowercase-hex"]}
{"id": "ser-033", "function": "to_string", "input": {"args": {"url": {"scheme": "https", "userinfo": null, "host": "[1:2:3:4:5:6:7::]", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"result": "https://[1:2:3:4:5:6:7::]/"}, "tags": ["ipv6", "compression"]}
```

```test-vectors
{"id": "ser-err-001", "function": "to_string", "input": {"args": {"url": {"scheme": "1http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme"]}
{"id": "ser-err-002", "function": "to_string", "input": {"args": {"url": {"scheme": "ht tp", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme"]}
{"id": "ser-err-003", "function": "to_string", "input": {"args": {"url": {"scheme": "ht:tp", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme"]}
{"id": "ser-err-004", "function": "to_string", "input": {"args": {"url": {"scheme": "h\u00e9llo", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme"]}
{"id": "ser-err-005", "function": "to_string", "input": {"args": {"url": {"scheme": "-http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "scheme"]}
{"id": "ser-err-006", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "u", "host": null, "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "authority-missing-host"]}
{"id": "ser-err-007", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": null, "port": 80, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "authority-missing-host"]}
{"id": "ser-err-008", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "u", "host": null, "port": 80, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "authority-missing-host"]}
{"id": "ser-err-009", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "exa mple.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "space"]}
{"id": "ser-err-010", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com:80", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "colon"]}
{"id": "ser-err-011", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[::1]:80", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "port-in-host"]}
{"id": "ser-err-012", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[::1", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "unterminated"]}
{"id": "ser-err-013", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[::1]x", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "trailing-junk"]}
{"id": "ser-err-014", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[::g]", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "bad-hex"]}
{"id": "ser-err-015", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[]", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "empty-literal"]}
{"id": "ser-err-016", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[1:2:3:4:5:6:7:8:9]", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "limit"]}
{"id": "ser-err-017", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "256.1.1.1", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "octet-range"]}
{"id": "ser-err-018", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "01.2.3.4", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv4", "leading-zero"]}
{"id": "ser-err-019", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "us@er.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "at-sign"]}
{"id": "ser-err-020", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "a/b", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "slash"]}
{"id": "ser-err-021", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com?x", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "question"]}
{"id": "ser-err-022", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "ex\u00e4mple.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "non-ascii"]}
{"id": "ser-err-023", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "exa\\mple.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "backslash"]}
{"id": "ser-err-024", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": -1, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "negative"]}
{"id": "ser-err-025", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 65536, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "limit"]}
{"id": "ser-err-026", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 70000, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "overflow"]}
{"id": "ser-err-027", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 99999999999, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "overflow"]}
{"id": "ser-err-028", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "relative", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "host-needs-absolute-path"]}
{"id": "ser-err-029", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "a/b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "host-needs-absolute-path"]}
{"id": "ser-err-030", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": null, "port": null, "path": "//x", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "double-slash-without-authority"]}
{"id": "ser-err-031", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a:b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "colon-in-first-segment"]}
{"id": "ser-err-032", "function": "to_string", "input": {"args": {"url": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a:b/c", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "colon-in-first-segment"]}
{"id": "ser-err-033", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "space"]}
{"id": "ser-err-034", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a\"b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "ser-err-035", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a<b>", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "forbidden-char"]}
{"id": "ser-err-036", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a\u00e9", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "non-ascii"]}
{"id": "ser-err-037", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a\\b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "backslash"]}
{"id": "ser-err-038", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a[1]", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "bracket"]}
{"id": "ser-err-039", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a?b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "delimiter"]}
{"id": "ser-err-040", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a#b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "path", "delimiter"]}
{"id": "ser-err-041", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/%", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "path"]}
{"id": "ser-err-042", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/%G1", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "path"]}
{"id": "ser-err-043", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "ex%GGample.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "host"]}
{"id": "ser-err-044", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "%", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "percent", "userinfo"]}
{"id": "ser-err-045", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "us er", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "space"]}
{"id": "ser-err-046", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "a@b", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "at-sign"]}
{"id": "ser-err-047", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "a/b", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "slash"]}
{"id": "ser-err-048", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "a[b", "host": "example.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "userinfo", "bracket"]}
{"id": "ser-err-049", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "a b", "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "space"]}
{"id": "ser-err-050", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "a#b", "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "delimiter"]}
{"id": "ser-err-051", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "a[]", "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "bracket"]}
{"id": "ser-err-052", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": "%", "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "query", "percent"]}
{"id": "ser-err-053", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": "a b"}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "space"]}
{"id": "ser-err-054", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": "a#b"}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "delimiter"]}
{"id": "ser-err-055", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/", "query": null, "fragment": "%G"}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "fragment", "percent"]}
{"id": "ser-err-056", "function": "to_string", "input": {"args": {"url": {"scheme": "1http", "userinfo": null, "host": "exa mple.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "precedence", "scheme-before-host"]}
{"id": "ser-err-057", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "u", "host": null, "port": null, "path": "/a b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "precedence", "missing-host-before-path"]}
{"id": "ser-err-058", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": "us er", "host": "exa mple.com", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "precedence", "userinfo-before-host"]}
{"id": "ser-err-059", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "exa mple.com", "port": 70000, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "precedence", "host-before-port"]}
{"id": "ser-err-060", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 70000, "path": "/a b", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "precedence", "port-before-path"]}
{"id": "ser-err-061", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a b", "query": "a b", "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "precedence", "path-before-query"]}
{"id": "ser-err-062", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "relative", "query": "%G", "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "precedence", "path-before-query"]}
{"id": "ser-err-063", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "x%G", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "precedence", "characters-before-structure"]}
{"id": "ser-err-064", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/%G a", "query": null, "fragment": null}}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "precedence", "leftmost"]}
{"id": "ser-err-065", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": null, "path": "/a %G", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "precedence", "leftmost"]}
{"id": "ser-err-066", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": "80", "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "non-integer"]}
{"id": "ser-err-067", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "example.com", "port": 80.5, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "port", "non-integer"]}
{"id": "ser-err-068", "function": "to_string", "input": {"args": {"url": {"scheme": "http", "userinfo": null, "host": "[fe80::1%25en0]", "port": null, "path": "/", "query": null, "fragment": null}}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "host", "ipv6", "zone-id", "percent"]}
```

### resolve()

```test-vectors
{"id": "resolve-001", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": null, "fragment": null}}, "tags": ["relative"]}
{"id": "resolve-002", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-003", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/g", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-004", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "/g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["absolute-path"]}
{"id": "resolve-005", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//other.com/g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "other.com", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["authority-override"]}
{"id": "resolve-006", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "?y"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "y", "fragment": null}}, "tags": ["query-only"]}
{"id": "resolve-007", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "#s"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": "s"}}, "tags": ["fragment-only"]}
{"id": "resolve-008", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": ""}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}}, "tags": ["empty-reference"]}
{"id": "resolve-009", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g?y#s"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": "y", "fragment": "s"}}, "tags": ["relative-full"]}
{"id": "resolve-010", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-011", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g:h"}}, "expected": {"result": {"scheme": "g", "userinfo": null, "host": null, "port": null, "path": "h", "query": null, "fragment": null}}, "tags": ["absolute"]}
{"id": "resolve-012", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./g/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-013", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g/"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g/", "query": null, "fragment": null}}, "tags": ["trailing-slash"]}
{"id": "resolve-014", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "g", "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["authority-override"]}
{"id": "resolve-015", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": ";x"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/;x", "query": null, "fragment": null}}, "tags": ["relative"]}
{"id": "resolve-016", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g;x?y#s"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g;x", "query": "y", "fragment": "s"}}, "tags": ["relative-full"]}
{"id": "resolve-017", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "."}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-018", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-019", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": ".."}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-020", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-021", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../.."}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-022", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../../"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-023", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../../../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["dot-segment", "above-root"]}
{"id": "resolve-024", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../../../../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["dot-segment", "above-root"]}
{"id": "resolve-025", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "/./g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-026", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "/../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["dot-segment", "above-root"]}
{"id": "resolve-027", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "/../a"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/a", "query": null, "fragment": null}}, "tags": ["dot-segment", "above-root"]}
{"id": "resolve-028", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "/a/b/c/./../../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/a/g", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-029", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g."}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g.", "query": null, "fragment": null}}, "tags": ["not-dot-segment"]}
{"id": "resolve-030", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": ".g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/.g", "query": null, "fragment": null}}, "tags": ["not-dot-segment"]}
{"id": "resolve-031", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g.."}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g..", "query": null, "fragment": null}}, "tags": ["not-dot-segment"]}
{"id": "resolve-032", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "..g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/..g", "query": null, "fragment": null}}, "tags": ["not-dot-segment"]}
{"id": "resolve-033", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/g", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-034", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./g/."}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g/", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-035", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g/./h"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g/h", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-036", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g/../h"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/h", "query": null, "fragment": null}}, "tags": ["dot-segment"]}
{"id": "resolve-037", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g?y/./x"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": "y/./x", "fragment": null}}, "tags": ["query", "not-dot-segment"]}
{"id": "resolve-038", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g#s/../x"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": null, "fragment": "s/../x"}}, "tags": ["fragment", "not-dot-segment"]}
{"id": "resolve-039", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "http:g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": null, "port": null, "path": "g", "query": null, "fragment": null}}, "tags": ["strict", "same-scheme"]}
{"id": "resolve-040", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "HTTP://Other.com/p"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "Other.com", "port": null, "path": "/p", "query": null, "fragment": null}}, "tags": ["scheme-lowercase"]}
{"id": "resolve-041", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./a:b"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/a:b", "query": null, "fragment": null}}, "tags": ["scheme-like-path"]}
{"id": "resolve-042", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "a:b"}}, "expected": {"result": {"scheme": "a", "userinfo": null, "host": null, "port": null, "path": "b", "query": null, "fragment": null}}, "tags": ["scheme-like-path", "absolute"]}
{"id": "resolve-043", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "  g  "}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": null, "fragment": null}}, "tags": ["whitespace", "strip"]}
{"id": "resolve-044", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "   "}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}}, "tags": ["whitespace", "empty-reference"]}
{"id": "resolve-045", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "?y#s"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "y", "fragment": "s"}}, "tags": ["query-only", "fragment"]}
{"id": "resolve-046", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "?"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "", "fragment": null}}, "tags": ["empty-query"]}
{"id": "resolve-047", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "#"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": ""}}, "tags": ["empty-fragment"]}
{"id": "resolve-048", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/", "query": "q", "fragment": null}, "reference": "g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": null, "fragment": null}}, "tags": ["trailing-slash"]}
{"id": "resolve-049", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c", "query": "q", "fragment": null}, "reference": "g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/g", "query": null, "fragment": null}}, "tags": ["trailing-slash"]}
{"id": "resolve-050", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "", "query": null, "fragment": null}, "reference": "g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["empty-base-path"]}
{"id": "resolve-051", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "", "query": null, "fragment": null}, "reference": "?y"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "", "query": "y", "fragment": null}}, "tags": ["empty-base-path", "query-only"]}
{"id": "resolve-052", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "", "query": null, "fragment": null}, "reference": ""}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["empty-base-path", "empty-reference"]}
{"id": "resolve-053", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "", "query": null, "fragment": null}, "reference": "../g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["empty-base-path", "above-root"]}
{"id": "resolve-054", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": "u:p", "host": "a", "port": 8080, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g"}}, "expected": {"result": {"scheme": "http", "userinfo": "u:p", "host": "a", "port": 8080, "path": "/b/c/g", "query": null, "fragment": null}}, "tags": ["base-authority-kept"]}
{"id": "resolve-055", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": "u:p", "host": "a", "port": 8080, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//h/g"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "h", "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["authority-override"]}
{"id": "resolve-056", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": "u:p", "host": "a", "port": 8080, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "?y"}}, "expected": {"result": {"scheme": "http", "userinfo": "u:p", "host": "a", "port": 8080, "path": "/b/c/d", "query": "y", "fragment": null}}, "tags": ["base-authority-kept", "query-only"]}
{"id": "resolve-057", "function": "resolve", "input": {"args": {"base": {"scheme": "urn", "userinfo": null, "host": null, "port": null, "path": "a:b", "query": null, "fragment": null}, "reference": "c"}}, "expected": {"result": {"scheme": "urn", "userinfo": null, "host": null, "port": null, "path": "c", "query": null, "fragment": null}}, "tags": ["base-no-authority"]}
{"id": "resolve-058", "function": "resolve", "input": {"args": {"base": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "a/b/c", "query": null, "fragment": null}, "reference": "../g"}}, "expected": {"result": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "a/g", "query": null, "fragment": null}}, "tags": ["base-no-authority"]}
{"id": "resolve-059", "function": "resolve", "input": {"args": {"base": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "a/b/c", "query": null, "fragment": null}, "reference": "/g"}}, "expected": {"result": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "/g", "query": null, "fragment": null}}, "tags": ["base-no-authority"]}
{"id": "resolve-060", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": "x"}, "reference": ""}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}}, "tags": ["base-fragment-dropped", "empty-reference"]}
{"id": "resolve-061", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": "x"}, "reference": "g?y"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": "y", "fragment": null}}, "tags": ["base-fragment-dropped"]}
{"id": "resolve-062", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "", "fragment": null}, "reference": ""}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "", "fragment": null}}, "tags": ["empty-query-kept", "empty-reference"]}
{"id": "resolve-063", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g?"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": "", "fragment": null}}, "tags": ["empty-query"]}
{"id": "resolve-064", "function": "resolve", "input": {"args": {"base": {"scheme": "file", "userinfo": null, "host": "", "port": null, "path": "/a/b/c", "query": null, "fragment": null}, "reference": "d"}}, "expected": {"result": {"scheme": "file", "userinfo": null, "host": "", "port": null, "path": "/a/b/d", "query": null, "fragment": null}}, "tags": ["empty-host"]}
{"id": "resolve-065", "function": "resolve", "input": {"args": {"base": {"scheme": "file", "userinfo": null, "host": "", "port": null, "path": "/a/b/c", "query": null, "fragment": null}, "reference": "/d"}}, "expected": {"result": {"scheme": "file", "userinfo": null, "host": "", "port": null, "path": "/d", "query": null, "fragment": null}}, "tags": ["empty-host"]}
{"id": "resolve-066", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/", "query": null, "fragment": null}, "reference": "../"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/", "query": null, "fragment": null}}, "tags": ["above-root", "trailing-slash"]}
{"id": "resolve-067", "function": "resolve", "input": {"args": {"base": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "a/b/c", "query": null, "fragment": null}, "reference": "/..//x"}}, "expected": {"result": {"scheme": "foo", "userinfo": null, "host": null, "port": null, "path": "//x", "query": null, "fragment": null}}, "tags": ["above-root", "empty-segment", "base-no-authority"]}
{"id": "resolve-068", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "http://x/a/../b/./c"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "x", "port": null, "path": "/b/c", "query": null, "fragment": null}}, "tags": ["dot-segment", "absolute"]}
{"id": "resolve-069", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//x/a/../b/./c"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "x", "port": null, "path": "/b/c", "query": null, "fragment": null}}, "tags": ["dot-segment", "authority-override"]}
{"id": "resolve-070", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g:a/./b/../c"}}, "expected": {"result": {"scheme": "g", "userinfo": null, "host": null, "port": null, "path": "a/c", "query": null, "fragment": null}}, "tags": ["dot-segment", "absolute", "opaque-path"]}
{"id": "resolve-071", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "a/%2e%2e/b"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/a/%2e%2e/b", "query": null, "fragment": null}}, "tags": ["percent-encoding", "not-dot-segment"]}
{"id": "resolve-072", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "%2e%2e/b"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/%2e%2e/b", "query": null, "fragment": null}}, "tags": ["percent-encoding", "not-dot-segment"]}
{"id": "resolve-073", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "./%2E/x"}}, "expected": {"result": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/%2E/x", "query": null, "fragment": null}}, "tags": ["percent-encoding", "not-dot-segment", "dot-segment"]}
{"id": "resolve-074", "function": "resolve", "input": {"args": {"base": {"scheme": "HTTP", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g"}}, "expected": {"result": {"scheme": "HTTP", "userinfo": null, "host": "a", "port": null, "path": "/b/c/g", "query": null, "fragment": null}}, "tags": ["base-scheme-as-given"]}
{"id": "resolve-075", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g:../a"}}, "expected": {"result": {"scheme": "g", "userinfo": null, "host": null, "port": null, "path": "a", "query": null, "fragment": null}}, "tags": ["dot-segment", "absolute", "opaque-path"]}
{"id": "resolve-076", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g:.."}}, "expected": {"result": {"scheme": "g", "userinfo": null, "host": null, "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["dot-segment", "absolute", "opaque-path"]}
{"id": "resolve-077", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g:./a"}}, "expected": {"result": {"scheme": "g", "userinfo": null, "host": null, "port": null, "path": "a", "query": null, "fragment": null}}, "tags": ["dot-segment", "absolute", "opaque-path"]}
{"id": "resolve-078", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g:."}}, "expected": {"result": {"scheme": "g", "userinfo": null, "host": null, "port": null, "path": "", "query": null, "fragment": null}}, "tags": ["dot-segment", "absolute", "opaque-path"]}
```

```test-vectors
{"id": "resolve-err-001", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": null, "fragment": null}, "reference": "g"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "relative-base"]}
{"id": "resolve-err-002", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "relative-base", "has-authority"]}
{"id": "resolve-err-003", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": null, "fragment": null}, "reference": "http://example.com/"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "absolute-reference"]}
{"id": "resolve-err-004", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": null, "fragment": null}, "reference": ""}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "empty-reference"]}
{"id": "resolve-err-005", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": null, "fragment": null}, "reference": "?q"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "query-only"]}
{"id": "resolve-err-006", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//g"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "authority-override"]}
{"id": "resolve-err-007", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": null, "fragment": null}, "reference": "http://[::1/"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "precedence", "base-before-reference"]}
{"id": "resolve-err-008", "function": "resolve", "input": {"args": {"base": {"scheme": "", "userinfo": null, "host": null, "port": null, "path": "a/b", "query": null, "fragment": null}, "reference": "g%GG"}}, "expected": {"error": "RelativeWithoutBase"}, "tags": ["invalid", "base-scheme", "precedence", "base-before-reference"]}
{"id": "resolve-err-009", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "1a:b"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "reference", "scheme", "digit-first"]}
{"id": "resolve-err-010", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": ":g"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "reference", "scheme", "empty-scheme"]}
{"id": "resolve-err-011", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "ht_tp://x/"}}, "expected": {"error": "InvalidScheme"}, "tags": ["invalid", "reference", "scheme", "underscore"]}
{"id": "resolve-err-012", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//[::1/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "reference", "host", "ipv6", "unterminated"]}
{"id": "resolve-err-013", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//ex ample.com/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "reference", "host", "space"]}
{"id": "resolve-err-014", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "http://256.1.1.1/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "reference", "host", "ipv4", "octet-range"]}
{"id": "resolve-err-015", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//example.com:99999/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "reference", "port", "limit"]}
{"id": "resolve-err-016", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//example.com:65536/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "reference", "port", "limit"]}
{"id": "resolve-err-017", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "http://example.com:abc/"}}, "expected": {"error": "InvalidPort"}, "tags": ["invalid", "reference", "port", "non-numeric"]}
{"id": "resolve-err-018", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g%GG"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "percent"]}
{"id": "resolve-err-019", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "percent", "trailing-percent"]}
{"id": "resolve-err-020", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "?q=%"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "percent", "query"]}
{"id": "resolve-err-021", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "#%2"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "percent", "fragment"]}
{"id": "resolve-err-022", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//us er@host/"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "userinfo", "space"]}
{"id": "resolve-err-023", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "?a b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "query", "space"]}
{"id": "resolve-err-024", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "#a#b"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "fragment", "second-hash"]}
{"id": "resolve-err-025", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "a b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "reference", "path", "space"]}
{"id": "resolve-err-026", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "../a b"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "reference", "path", "space", "dot-segment"]}
{"id": "resolve-err-027", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g\\h"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "reference", "path", "backslash"]}
{"id": "resolve-err-028", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g\u00e9"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "reference", "path", "non-ascii"]}
{"id": "resolve-err-029", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "//ex ample:abc/"}}, "expected": {"error": "InvalidHost"}, "tags": ["invalid", "reference", "precedence", "host-before-port"]}
{"id": "resolve-err-030", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a", "port": null, "path": "/b/c/d", "query": "q", "fragment": null}, "reference": "g b?%GG"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "reference", "precedence", "path-before-query"]}
{"id": "resolve-err-031", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a.test", "port": null, "path": "/b", "query": null, "fragment": null}, "reference": "c\u0001d"}}, "expected": {"error": "InvalidPath"}, "tags": ["invalid", "reference", "path", "control-byte"]}
{"id": "resolve-err-032", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a.test", "port": null, "path": "/b", "query": null, "fragment": null}, "reference": "?c\nd"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "query", "control-byte"]}
{"id": "resolve-err-033", "function": "resolve", "input": {"args": {"base": {"scheme": "http", "userinfo": null, "host": "a.test", "port": null, "path": "/b", "query": null, "fragment": null}, "reference": "#c\u0001d"}}, "expected": {"error": "InvalidEncoding"}, "tags": ["invalid", "reference", "fragment", "control-byte"]}
```
