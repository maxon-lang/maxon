---
feature: url
status: experimental
keywords: [url, uri, parsing, rfc3986, scheme, host, port, path, query, fragment]
category: stdlib
---

# URL

## Documentation

The `URL` type provides RFC 3986 compliant URI parsing, serialization, and reference resolution.

### Parsing a URL

Use `URL.parse()` to decompose a URI string into its components:

```text
let url = try URL.parse("https://example.com:8080/path?q=1#top") otherwise 'err'
  // handle error
end 'err'
print(url.scheme)    // "https"
print(url.path)      // "/path"
```

A URL holds only the characters that RFC 3986 lets its parts hold: `URL.parse` refuses a raw space, `"`, `<`, `>`, `\`, `^`,
`` ` ``, `{`, `|`, `}`, a character that is not ASCII, and `[` or `]` outside an IP literal. Write such a character
percent-encoded. A host of four numbers is an IPv4 address or refused: `http://256.1.1.1/` is `invalidHost`.

`specs/canra-url.md` holds `URL` to the vectors of the saved spec `canra/url`.

### URL Components

- `scheme` and `path` are fields, always available
- `host()`, `port()`, `userinfo()`, `query()`, `fragment()` throw `URLError.fieldNotPresent` if not set in the URL
- Use `try ... otherwise` to handle missing components:

```text
let port = try url.port() otherwise 443
let query = try url.query() otherwise ""
```

### Serialization

Use `toString()` to reconstruct a URL string from its components:

```text
let url = try URL.parse("https://example.com/path") otherwise return 1
print(url.toString())  // "https://example.com/path"
```

### Reference Resolution

Use `URL.resolve()` to resolve a relative reference against a base URL per RFC 3986 Section 5:

```text
let base = try URL.parse("http://a/b/c/d?q") otherwise return 1
let resolved = try URL.resolve(base, reference: "../g") otherwise return 1
print(resolved.toString())  // "http://a/b/g"
```

### Error Types

```text
enum URLError implements Error
  invalidScheme
  invalidHost
  invalidPort
  invalidEncoding
  emptyInput
  relativeWithoutBase
  fieldNotPresent
  invalidPath
end 'URLError'
```

## Tests

### Parse Tests

<!-- test: url.parse-basic -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
https

```

<!-- test: url.parse-path -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com/path/to/resource") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	let host = try url.host() otherwise 'nohost'
		return 2
	end 'nohost'
	print("{host}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
https
example.com
/path/to/resource
```

<!-- test: url.parse-full -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com:8080/path?query=value#frag") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("{host}\n")
	let port = try url.port() otherwise 'np'
		return 3
	end 'np'
	print("{port}\n")
	print("{url.path}\n")
	let query = try url.query() otherwise 'nq'
		return 4
	end 'nq'
	print("{query}\n")
	let frag = try url.fragment() otherwise 'nf'
		return 5
	end 'nf'
	print("{frag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
https
example.com
8080
/path
query=value
frag
```

<!-- test: url.parse-userinfo -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("ftp://user:pass@ftp.example.com/files") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	let ui = try url.userinfo() otherwise 'nui'
		return 2
	end 'nui'
	print("{ui}\n")
	let host = try url.host() otherwise 'nh'
		return 3
	end 'nh'
	print("{host}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ftp
user:pass
ftp.example.com
/files
```

<!-- test: url.parse-ipv6 -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("http://[::1]:8080/path") otherwise 'err'
		return 1
	end 'err'
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("{host}\n")
	let port = try url.port() otherwise 'np'
		return 3
	end 'np'
	print("{port}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
::1
8080
/path
```

<!-- test: url.an-ip-literal-host-is-bare-and-its-authority-spelling-keeps-the-brackets -->
`host()` answers the address a socket connects to, so an IP literal loses its brackets there, as Go's `Hostname()`
does; `authorityHost()` answers the host as the authority spells it, brackets kept, which is what a `Host` header or a
serialized URL carries (Go's `Host` without its port). A name or an IPv4 address is the same in both. `toString()`, `==`
and `resolve` see the authority spelling, so `[::1]` survives a round trip and `[v1.fe]` stays distinct from the name
`v1.fe`.
```maxon
function show(spelled String)
	let url = try URL.parse(spelled) otherwise return
	let host = try url.host() otherwise "no-host"
	let authorityHost = try url.authorityHost() otherwise "no-host"
	print("{spelled} -> host={host} authorityHost={authorityHost} string={url}\n")
end 'show'

function main() returns ExitCode
	show("http://[::1]:8080/p")
	show("http://[2001:db8::7]/")
	show("http://[v1.fe]/")
	show("http://v1.fe/")
	show("http://example.com:81/")
	show("http://127.0.0.1/")
	show("mailto:user@example.com")
	let literal = try URL.parse("http://[v1.fe]/") otherwise return 1
	let name = try URL.parse("http://v1.fe/") otherwise return 2
	let base = try URL.parse("http://[::1]:8080/a/b") otherwise return 3
	let resolved = try URL.resolve(base, reference: "c") otherwise return 4
	let resolvedHost = try resolved.host() otherwise "no-host"
	let resolvedAuthority = try resolved.authorityHost() otherwise "no-host"
	print("literal equals name: {literal.equals(name)}\n")
	print("resolved: {resolved} {resolvedHost} {resolvedAuthority}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://[::1]:8080/p -> host=::1 authorityHost=[::1] string=http://[::1]:8080/p
http://[2001:db8::7]/ -> host=2001:db8::7 authorityHost=[2001:db8::7] string=http://[2001:db8::7]/
http://[v1.fe]/ -> host=v1.fe authorityHost=[v1.fe] string=http://[v1.fe]/
http://v1.fe/ -> host=v1.fe authorityHost=v1.fe string=http://v1.fe/
http://example.com:81/ -> host=example.com authorityHost=example.com string=http://example.com:81/
http://127.0.0.1/ -> host=127.0.0.1 authorityHost=127.0.0.1 string=http://127.0.0.1/
mailto:user@example.com -> host=no-host authorityHost=no-host string=mailto:user@example.com
literal equals name: false
resolved: http://[::1]:8080/a/c ::1 [::1]
```

<!-- test: url.parse-mailto -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("mailto:user@example.com") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
mailto
user@example.com
```

<!-- test: url.parse-urn -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("urn:isbn:0451450523") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
urn
isbn:0451450523
```

<!-- test: url.parse-scheme-lowercase -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("HTTP://Example.COM/Path") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("{host}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http
Example.COM
/Path
```

<!-- test: url.parse-empty-query -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com/path?") otherwise 'err'
		return 1
	end 'err'
	let query = try url.query() otherwise 'nq'
		return 2
	end 'nq'
	print("query='{query}'\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
query=''
/path
```

<!-- test: url.parse-empty-fragment -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com/path#") otherwise 'err'
		return 1
	end 'err'
	let frag = try url.fragment() otherwise 'nf'
		return 2
	end 'nf'
	print("fragment='{frag}'\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
fragment=''
/path
```

<!-- test: url.parse-percent-encoding -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com/a%20b") otherwise 'err'
		return 1
	end 'err'
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
/a%20b
```

<!-- test: url.parse-port -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com:443/") otherwise 'err'
		return 1
	end 'err'
	let port = try url.port() otherwise 'np'
		return 2
	end 'np'
	print("{port}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
443
/
```

<!-- test: url.parse-file-uri -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("file:///home/user/file.txt") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("host='{host}'\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
file
host=''
/home/user/file.txt
```

<!-- test: url.parse-scheme-chars -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("custom+scheme.v2://host/path") otherwise 'err'
		return 1
	end 'err'
	print("{url.scheme}\n")
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("{host}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
custom+scheme.v2
host
```

<!-- test: url.parse-relative -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("/relative/path?q=1#f") otherwise 'err'
		return 1
	end 'err'
	print("scheme='{url.scheme}'\n")
	print("{url.path}\n")
	let query = try url.query() otherwise 'nq'
		return 2
	end 'nq'
	print("{query}\n")
	let frag = try url.fragment() otherwise 'nf'
		return 3
	end 'nf'
	print("{frag}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
scheme=''
/relative/path
q=1
f
```

<!-- test: url.parse-protocol-relative -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("//example.com/path") otherwise 'err'
		return 1
	end 'err'
	print("scheme='{url.scheme}'\n")
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("{host}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
scheme=''
example.com
/path
```

<!-- test: url.parse-ipv4 -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("http://192.168.1.1:3000/api") otherwise 'err'
		return 1
	end 'err'
	let host = try url.host() otherwise 'nh'
		return 2
	end 'nh'
	print("{host}\n")
	let port = try url.port() otherwise 'np'
		return 3
	end 'np'
	print("{port}\n")
	print("{url.path}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
192.168.1.1
3000
/api
```

<!-- test: url.parse-userinfo-no-pass -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://user@example.com/path") otherwise 'err'
		return 1
	end 'err'
	let ui = try url.userinfo() otherwise 'nui'
		return 2
	end 'nui'
	print("{ui}\n")
	let host = try url.host() otherwise 'nh'
		return 3
	end 'nh'
	print("{host}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
user
example.com
```

### Parse Error Tests

<!-- test: url.parse-err-empty -->
```maxon
function main() returns ExitCode
	try URL.parse("") otherwise 'err'
		print("emptyInput\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
emptyInput
```

<!-- test: url.parse-err-whitespace -->
```maxon
function main() returns ExitCode
	try URL.parse("   ") otherwise 'err'
		print("emptyInput\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
emptyInput
```

<!-- test: url.parse-err-port-overflow -->
```maxon
function main() returns ExitCode
	try URL.parse("https://example.com:99999/path") otherwise 'err'
		print("invalidPort\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
invalidPort
```

<!-- test: url.parse-err-port-alpha -->
```maxon
function main() returns ExitCode
	try URL.parse("https://example.com:abc/path") otherwise 'err'
		print("invalidPort\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
invalidPort
```

<!-- test: url.parse-err-bad-percent -->
```maxon
function main() returns ExitCode
	try URL.parse("https://example.com/path%GG") otherwise 'err'
		print("invalidEncoding\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
invalidEncoding
```

<!-- test: url.parse-err-truncated-percent -->
```maxon
function main() returns ExitCode
	try URL.parse("https://example.com/path%2") otherwise 'err'
		print("invalidEncoding\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
invalidEncoding
```

<!-- test: url.a-control-byte-is-refused-anywhere -->
A control byte is refused in every part of a URL, and in a reference that is resolved, with the error of its part; the
spaces, tabs and line ends at the ends of a text are left out as ever.
```maxon
function verdict(spelled String) returns String
	let url = try URL.parse(spelled) otherwise (e) 'refused'
		return e.name
	end 'refused'
	return "[{url}]"
end 'verdict'

function main() returns ExitCode
	for spelled in ["ht\ntp://h/", "http://a\r\nb@h/", "http://h\0/", "http://h/a\nb", "http://h/?q=\tz", "http://h/#a\rb", "http://h/#\u007f", "x:a\u0001", " http://h/\r\n", "\thttp://h/?q#f\n"] 'texts'
		print("{verdict(spelled)}\n")
	end 'texts'
	let base = try URL.parse("http://h/a") otherwise return 1
	for reference in ["b\nc", "#\r\nX: y", "//u\n@h/", "b\n"] 'references'
		let resolved = try URL.resolve(base, reference: reference) otherwise (e) 'refused'
			print("{e.name}\n")
			continue 'references'
		end 'refused'
		print("[{resolved}]\n")
	end 'references'
	return 0
end 'main'
```
```stdout
invalidScheme
invalidEncoding
invalidHost
invalidPath
invalidEncoding
invalidEncoding
invalidEncoding
invalidPath
[http://h/]
[http://h/?q#f]
invalidPath
invalidEncoding
invalidEncoding
[http://h/b]
```
```exitcode
0
```

<!-- test: url.parse-err-colon-start -->
```maxon
function main() returns ExitCode
	try URL.parse("://missing-scheme") otherwise 'err'
		print("invalidScheme\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
invalidScheme
```

<!-- test: url.parse-err-digit-scheme -->
```maxon
function main() returns ExitCode
	try URL.parse("1http://example.com") otherwise 'err'
		print("invalidScheme\n")
		return 0
	end 'err'
	return 1
end 'main'
```
```exitcode
0
```
```stdout
invalidScheme
```

<!-- test: url.parse-authority-is-read-to-its-grammar -->
```maxon
function verdict(spelled String) returns String
	let url = try URL.parse(spelled) otherwise (e) 'refused'
		return e.name
	end 'refused'
	let host = try url.host() otherwise "no-host"
	let port = try url.port() otherwise 0
	return "host={host} port={port}"
end 'verdict'

function main() returns ExitCode
	let spellings = ["http://[zz]:1/", "http://a b/", "http://:80/", "http://[::1]x/", "http://exa^mple.com/", "http://host:99999/", "http://host:8x/", "http://[::1]:8080/p", "http://host:/p", "http://exa%41mple.com/", "http://[v1.fe80::a+en1]/", "file:///etc/hosts"]
	for spelled in spellings 'eachSpelling'
		print("{spelled} -> {verdict(spelled)}\n")
	end 'eachSpelling'
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://[zz]:1/ -> invalidHost
http://a b/ -> invalidHost
http://:80/ -> host= port=80
http://[::1]x/ -> invalidHost
http://exa^mple.com/ -> invalidHost
http://host:99999/ -> invalidPort
http://host:8x/ -> invalidPort
http://[::1]:8080/p -> host=::1 port=8080
http://host:/p -> host=host port=0
http://exa%41mple.com/ -> host=exa%41mple.com port=0
http://[v1.fe80::a+en1]/ -> host=v1.fe80::a+en1 port=0
file:///etc/hosts -> host= port=0
```

### toString Tests

<!-- test: url.tostring-basic -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com/path") otherwise 'err'
		return 1
	end 'err'
	print("{url}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
https://example.com/path
```

<!-- test: url.tostring-full -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("https://example.com:8080/?q=1#top") otherwise 'err'
		return 1
	end 'err'
	print("{url}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
https://example.com:8080/?q=1#top
```

<!-- test: url.tostring-userinfo -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("ftp://user:pass@ftp.example.com/files") otherwise 'err'
		return 1
	end 'err'
	print("{url}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
ftp://user:pass@ftp.example.com/files
```

<!-- test: url.tostring-mailto -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("mailto:user@example.com") otherwise 'err'
		return 1
	end 'err'
	print("{url}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
mailto:user@example.com
```

<!-- test: url.tostring-ipv6 -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("http://[::1]:8080/path") otherwise 'err'
		return 1
	end 'err'
	print("{url}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://[::1]:8080/path
```

<!-- test: url.tostring-file -->
```maxon
function main() returns ExitCode
	let url = try URL.parse("file:///home/user/file.txt") otherwise 'err'
		return 1
	end 'err'
	print("{url}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
file:///home/user/file.txt
```

### resolve Tests

<!-- test: url.resolve-relative -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "g") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/c/g
```

<!-- test: url.resolve-dot -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "./g") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/c/g
```

<!-- test: url.resolve-dotdot -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "../g") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/g
```

<!-- test: url.resolve-absolute -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "/g") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/g
```

<!-- test: url.resolve-authority -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "//other.com/g") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://other.com/g
```

<!-- test: url.resolve-query-only -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "?y") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/c/d?y
```

<!-- test: url.resolve-fragment-only -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "#s") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/c/d?q#s
```

<!-- test: url.resolve-empty -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/c/d?q
```

<!-- test: url.resolve-full-relative -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "g?y#s") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/b/c/g?y#s
```

<!-- test: url.resolve-double-dotdot -->
```maxon
function main() returns ExitCode
	let base = try URL.parse("http://a/b/c/d?q") otherwise 'err'
		return 1
	end 'err'
	let resolved = try URL.resolve(base, reference: "../../g") otherwise 'err2'
		return 2
	end 'err2'
	print("{resolved}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
http://a/g
```

### A URL and its text are one

RFC 3986 lets no path start with two slashes where there is no authority (section 3.3), since the text would name one, and
says nothing of what to write for one that resolving gives; `/.//a` is a valid path. `parse` leaves out the whitespace at the
ends of its text. So where `resolve` meets such a path it writes `/.` before it,
and the whitespace that a part left out had behind it goes with that part: the URL it gives is the one its text spells.

<!-- test: url.resolve-gives-a-path-of-two-slashes-no-authority -->
```maxon
function shown(base String, reference String) returns String
	let from = try URL.parse(base) otherwise panic("the base parses")
	let url = try URL.resolve(from, reference: reference) otherwise panic("the reference resolves")
	let host = try url.host() otherwise "no host"
	let again = try URL.parse(url.toString()) otherwise panic("the text parses")
	return "[{url}] path [{url.path}], {host}, the same again: {again.equals(url)}"
end 'shown'

function main() returns ExitCode
	print("{shown("x:/a/b", reference: "/..//h/p")}\n")
	print("{shown("x:/a/b", reference: "..//h")}\n")
	print("{shown("x:/a", reference: "y:/.//h")}\n")
	print("{shown("x://o/a", reference: "/..//h/p")}\n")
	print("{shown("x:/a?q#f", reference: " ")}\n")
	print("{shown("x:/a", reference: "/.//h")}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
[x:/.//h/p] path [/.//h/p], no host, the same again: true
[x:/.//h] path [/.//h], no host, the same again: true
[y:/.//h] path [/.//h], no host, the same again: true
[x://o//h/p] path [//h/p], o, the same again: true
[x:/a?q] path [/a], no host, the same again: true
[x:/.//h] path [/.//h], no host, the same again: true
```

<!-- test: url.the-text-of-a-url-parses-to-the-url -->
Random texts of the pieces a URL's grammar turns on, a fixed sequence of them: each that parses, and each reference that
resolves against the last base, gives a URL whose text parses to the same URL, and resolves nothing to another host than its
text names.
```maxon
typealias State = int(0 to 2147483647)

typealias Pieces = Array with String

type Draws
	var state as State

	static function from(state State) returns Draws
		return Draws{state: state}
	end 'from'

	// upTo draws a number below `bound`, by a linear congruence whose high bits are taken.
	function upTo(mutates self, bound Count) returns Count
		let next = (self.state as Count * 1103515245 + 12345) mod 2147483648
		self.state = next as State
		return try (next / 65536) mod bound otherwise panic("a draw below nothing")
	end 'upTo'

	function text(mutates self, pieces Pieces, most Count) returns String
		var made = ""
		for _ in 0 to self.upTo(most) 'piece'
			let piece = try pieces.get(self.upTo(pieces.count())) otherwise panic("a draw below the count")
			made = "{made}{piece}"
		end 'piece'
		return made
	end 'text'
end 'Draws'

function parsesToItself(url URL) returns bool
	let again = try URL.parse(url.toString()) otherwise return url.toString().isEmpty()
	return again.equals(url)
end 'parsesToItself'

function main() returns ExitCode
	let pieces = Pieces from ["x:", "http:", ":", "/", "/", "//", "/.", "/..", "..", ".", "@", "h", "a", "[::1]", ":81", ":0", "?", "#", "%41", " ", "\t", "\n", "\u0301", "é", "\\"]
	var draws = Draws.from(602)
	var base = try URL.parse("x:/a/b") otherwise panic("the first base parses")
	var parsed = 0 as Count
	var resolved = 0 as Count
	for _ in 0 upto 200000 'texts'
		let text = draws.text(pieces, most: 7)
		if let url = try URL.parse(text) 'parses'
			parsed = parsed + 1
			if not parsesToItself(url) then print("parse of [{text}] gives [{url}]\n")
			if not url.scheme.isEmpty() and draws.upTo(4) == 0 then base = url.clone()
		end 'parses'
		if let url = try URL.resolve(base, reference: text) 'resolves'
			resolved = resolved + 1
			if not parsesToItself(url) then print("[{text}] against [{base}] gives [{url}]\n")
		end 'resolves'
	end 'texts'
	print("many of each: {parsed > 50000} {resolved > 50000}\n")
	return 0
end 'main'
```
```exitcode
0
```
```stdout
many of each: true true
```
