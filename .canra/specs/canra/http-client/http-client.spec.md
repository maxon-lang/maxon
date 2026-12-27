+++
name = "http-client"
version = "4"
title = "HTTP Client"
keywords = ["http", "https", "client", "networking", "web", "request", "response", "rest"]

[api]
functions = ["request", "build_request", "parse_response"]
types = ["Request", "Response", "Header", "HttpMethod", "HttpError", "RequestOptions", "Body"]

[references]
items = [
  { label = "RFC 9110 (HTTP Semantics)", url = "https://www.rfc-editor.org/rfc/rfc9110.html" },
  { label = "RFC 9112 (HTTP/1.1)", url = "https://www.rfc-editor.org/rfc/rfc9112.html" },
  { label = "RFC 9111 (HTTP Caching)", url = "https://www.rfc-editor.org/rfc/rfc9111.html" },
]

[test-vectors]
inline = true
+++

## Overview

This spec defines an HTTP client library with three functions:

- **request** -- sends an HTTP request to a server and returns the response. Handles connection management, TLS, redirects, timeouts, and header normalization.
- **build_request** -- constructs a well-formed HTTP request from its component parts without sending it. Useful for inspection, logging, or custom transport.
- **parse_response** -- parses a raw HTTP response (status line + headers + body) into a structured `Response` object.

Follows RFC 9110 (HTTP Semantics) and RFC 9112 (HTTP/1.1). This spec covers HTTP/1.1 request/response semantics. Implementations SHOULD support HTTPS (TLS) via the platform's TLS stack.

**Out of scope:** HTTP/2 and HTTP/3 framing, WebSockets, cookie jar management, multipart form encoding, OAuth/authentication flows, connection pooling internals, proxy tunneling (CONNECT), caching (RFC 9111), content negotiation, HTTP trailers, transfer-encoding chunked encoding/decoding internals (handled transparently).

## Types

### HttpMethod

```pseudocode
type HttpMethod =
  | GET
  | HEAD
  | POST
  | PUT
  | DELETE
  | PATCH
  | OPTIONS
  | TRACE
  | Custom(String)
```

Standard HTTP methods. `Custom` allows arbitrary method strings for extensibility. Method names are case-sensitive and conventionally uppercase per RFC 9110 Section 9.1.

### Header

```pseudocode
type Header = {
  name: String,     // Case-insensitive field name, stored lowercase
  value: String,    // Field value (trimmed in a parsed Response; stored as given by build_request)
}
```

HTTP field (header) name-value pair. Names MUST be stored in lowercase for consistent lookup. In a `Response` produced by `parse_response` or `request`, values MUST have leading and trailing OWS (optional whitespace) trimmed per RFC 9110 Section 5.5. `build_request` does not trim: a caller-supplied value is stored exactly as given (`  padded  ` stays `  padded  `).

### Body

```pseudocode
type Body =
  | None
  | Text(String)
  | Bytes(Bytes)
```

Request or response body content. `None` indicates no body (e.g., GET requests, 204 responses).

### RequestOptions

```pseudocode
type RequestOptions = {
  timeout_ms: Int?,           // Total request timeout in milliseconds
  follow_redirects: Bool?,    // Whether to follow 3xx redirects (default: true)
  max_redirects: Int?,        // Maximum redirect hops (default: 10)
  verify_tls: Bool?,          // Whether to verify TLS certificates (default: true)
  headers: [Header]?,         // Additional headers to include
}
```

Optional configuration for request behavior. All fields have sensible defaults.

### Request

```pseudocode
type Request = {
  method: HttpMethod,
  url: String,
  headers: [Header],
  body: Body,
}
```

A fully constructed HTTP request ready to send or serialize.

### Response

```pseudocode
type Response = {
  status: Int,           // HTTP status code (100-599)
  reason: String,        // Reason phrase (e.g., "OK", "Not Found")
  headers: [Header],
  body: Body,
  url: String,           // Final URL after any redirects
  redirects: Int,        // Number of redirects followed
}
```

An HTTP response with status, headers, body, and redirect metadata.

### HttpError

```pseudocode
type HttpError =
  | InvalidUrl(message: String)
  | ConnectionFailed(message: String)
  | Timeout(message: String)
  | TlsError(message: String)
  | TooManyRedirects(message: String)
  | InvalidResponse(message: String)
  | RequestBuildError(message: String)
```

Implementations MAY collapse this into a single error type with a code/kind field.

When each variant is returned:

| Variant | Returned when |
|---|---|
| `InvalidUrl` | The URL fails the validity rules under `build_request` (wrong or missing scheme, empty host, bad port). |
| `RequestBuildError` | The method is not a token, or a caller-supplied header name is not a token or its value contains CR, LF or NUL. |
| `ConnectionFailed` | DNS resolution fails, or the TCP connection is refused, reset by the operating system, or cannot be opened. A failure to connect to an `https` URL is `ConnectionFailed`, never `TlsError`: `TlsError` needs a TCP connection that was opened. A connection that closes cleanly before any response byte arrives is `InvalidResponse`, not `ConnectionFailed`. |
| `TlsError` | The TCP connection opened but the TLS handshake failed, including certificate verification failure or a server that does not speak TLS. |
| `Timeout` | The single `timeout_ms` deadline expires. It covers DNS, connect, TLS, sending, reading and every redirect hop together. |
| `InvalidResponse` | The bytes read are not a well-formed response (see `parse_response`), the connection closed before the body promised by the headers was complete, or it closed cleanly before any response byte arrived. |
| `TooManyRedirects` | A redirect would be followed after `max_redirects` hops were already followed. |

**Error precedence.** Errors are detected in the order the algorithm runs: `InvalidUrl`, then `RequestBuildError`, both before any network I/O; then `ConnectionFailed`, `TlsError`, `Timeout` and `InvalidResponse` in the order the connection reaches them; `TooManyRedirects` when a redirect response is reached.
An input that breaks two rules before the network gets the earlier error: a bad URL with a bad header is `InvalidUrl`, and a bad header on an unreachable host is `RequestBuildError`, not `ConnectionFailed`.

## Functions

### request

```pseudocode
request(method: HttpMethod, url: String, body: Body = None, options: RequestOptions = {}) -> Response | HttpError
```

Sends an HTTP request and returns the response.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `method` | HttpMethod | yes | HTTP method to use |
| `url` | String | yes | Target URL (absolute, with scheme) |
| `body` | Body | no | Request body (default: None) |
| `options` | RequestOptions | no | Request configuration |

**Returns:** `Response` on success, `HttpError` on failure.

**Algorithm:**

1. Parse `url` using the URL spec's `parse()`. If parsing fails, return `InvalidUrl`.
2. Validate the scheme is `http` or `https`. If not, return `InvalidUrl`.
3. Build the request using `build_request(method, url, body, options)`. If it returns an error (`InvalidUrl` or `RequestBuildError`), return that error without any network I/O.
4. Resolve the host to an IP address. If DNS resolution fails, return `ConnectionFailed`.
5. Open a TCP connection to the resolved address on the target port (default 80 for HTTP, 443 for HTTPS). If the connection fails or times out, return `ConnectionFailed`.
6. If the scheme is `https`, perform a TLS handshake. If `verify_tls` is true (default), validate the server certificate against the system trust store. If TLS fails (including an untrusted or mismatched certificate, or a server that answers the handshake with plain HTTP), return `TlsError`. If `verify_tls` is false the certificate is not validated. `verify_tls` has no effect on `http` URLs.
7. Send the serialized HTTP request over the connection.
8. Read the response: status line, headers, and body. If the response is malformed under the `parse_response` rules (including a status code outside 100-599), return `InvalidResponse`. If the connection closes cleanly before any byte of the response arrives, return `InvalidResponse`.
   a. A response with status 100-199 other than 101 is an interim response: discard it (status line and headers) and read the next response on the same connection, repeating as needed. A `100 Continue` followed by `200 OK` returns the 200. A 101 is returned as the response. (`parse_response` sees one buffer and does not skip interim responses.)
   b. A response to a `HEAD` request, and any 101, 204 or 304 response, has no body: its `body` is empty whatever `Content-Length` or `Transfer-Encoding` say, and no body bytes are read.
9. Handle `Transfer-Encoding: chunked` transparently -- dechunk the body before returning. A `Transfer-Encoding` that `parse_response` step 4b refuses, one beside a `Content-Length` included, is `InvalidResponse`. A chunk framing error, or a connection closed before the last chunk, is `InvalidResponse`.
10. Handle `Content-Length` -- read exactly that many bytes for the body. Several `Content-Length` headers are `InvalidResponse`, as in `parse_response` step 4c. If the connection closes before that many bytes arrive, return `InvalidResponse`.
11. If the response status is 301, 302, 303, 307 or 308 and `follow_redirects` is true, follow the redirect. Any other 3xx status (300, 304, 305, 306) is returned as the response, even when it has a `Location` header. Check in this order:
    a. Extract the `Location` header. If missing, return the response as-is.
    b. If the number of redirects already followed equals `max_redirects` (default 10), return `TooManyRedirects`.
       So a chain of exactly `max_redirects` redirect responses followed by a non-redirect response succeeds with `redirects == max_redirects`, a chain one longer fails, and a `max_redirects` of 0 fails on the first redirect response (unless `follow_redirects` is false, which returns the 3xx response as-is with `redirects == 0`). This check comes before the new URL is examined.
    c. Resolve the `Location` value against the current request URL (RFC 3986). If the target has no fragment, it inherits the fragment of the current URL (RFC 9110 Section 7.1.2). If the resulting URL is invalid under the `build_request` URL rules (for example scheme `ftp` or an empty host), return `InvalidUrl`.
    d. For 301, 302 and 303, change the method to GET (a `HEAD` request stays `HEAD`) and remove the body and the `content-length`, `content-type` and `transfer-encoding` headers (RFC 9110 Section 15.4).
    e. For 307 and 308, preserve the method, the body and those headers.
    f. If the new URL's origin (scheme, host and port) differs from the current URL's, drop the caller's `Authorization` header and any caller-supplied `Host` header (`Host` is then derived from the new URL). When the origin is the same both are kept. A redirect from `https` to `http` is followed, never refused; it changes the origin, so `Authorization` is dropped.
    g. Send the new request by running steps 3 to 11 again with the new method, URL, body and remaining caller headers. Each hop counts toward `redirects`.
12. Return the `Response`. Its `url` is the final URL (a request that was not redirected keeps the URL as given, fragment included) and `redirects` is the number of hops followed.

**Deadline.** When `timeout_ms` is set it is one deadline for the whole call, measured from the start of `request()`: DNS, connect, TLS handshake, sending, reading and every redirect hop draw from the same remaining time. A chain of hops that each finish within `timeout_ms` but together exceed it is `Timeout`.

### build_request

```pseudocode
build_request(method: HttpMethod, url: String, body: Body = None, options: RequestOptions = {}) -> Request | HttpError
```

Constructs a well-formed `Request` without sending it.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `method` | HttpMethod | yes | HTTP method |
| `url` | String | yes | Target URL |
| `body` | Body | no | Request body (default: None) |
| `options` | RequestOptions | no | Request configuration |

**Returns:** `Request` on success, `HttpError` on failure.

**Algorithm:**

1. Parse `url`. If invalid, return `InvalidUrl`. A URL is valid when all of these hold:
   a. It has the form `scheme://host...`, with the scheme (case-insensitive) `http` or `https`. A URL with no scheme (`example.com/path`), a scheme-relative URL (`//example.com/path`), a relative path, an empty string, a missing `//` (`http:/example.com`, `http//example.com`) or any other scheme (`ftp`, `file`, `mailto`, `httpx`) is invalid.
   b. The host is non-empty: a registered name, an IPv4 address, or an IPv6 literal in square brackets (`http://[::1]:8080/`).
   c. A port, when present, is decimal digits only and at most 65535: `:65535` is valid, `:65536` and `:99999` are not, and neither is a non-numeric port such as `:abc`. An empty port (`http://example.com:/`) is valid and counts as no port (RFC 3986 allows it): the default port is used and `Host` omits it.
2. If `method` is not a token, return `RequestBuildError`. A method is a token when it is non-empty and every character is a letter, a digit, or one of these characters: `` ! # $ % & ' * + - . ^ _ ` | ~ `` (written here separated by spaces). All standard methods and any `Custom` method that is a token pass; `GE T`, the empty string, `GET/` and a method containing CR or LF do not.
3. Validate every header in `options.headers` before adding any default header. A header name MUST be a non-empty token (the same characters as a method), so a name with a space, a colon, a CR or LF, a parenthesis, or no characters is rejected. A header value MUST NOT contain CR (0x0D), LF (0x0A) or NUL (0x00); the value may contain SP and HTAB. If any header fails, return `RequestBuildError`.
   The value is rejected, never sanitized or stripped. One bad header fails the whole call, wherever it sits in the list. (Other control characters in values are not specified; implementations MAY reject them, and no vector tests them.)
4. Initialize headers list from `options.headers` (or empty if not provided), names normalized to lowercase and values left exactly as given (not trimmed).
5. Set `Host` header to the host (and port, if non-default) from the parsed URL, unless already provided (the check is case-insensitive).
6. If body is not `None`:
   a. If no `Content-Length` header is provided, calculate and add it (byte length of body; a `Text` body is measured in UTF-8 bytes, not characters).
   b. If no `Content-Type` header is provided, set it to `application/octet-stream` for `Bytes` or `text/plain; charset=utf-8` for `Text`.
7. If no `User-Agent` header is provided, set a default (e.g., `canra-http-client/1.0`).
8. If no `Accept` header is provided, set it to `*/*`.
9. If no `Connection` header is provided, set it to `close`.
10. Return the `Request` with method, url (unchanged), headers, and body.

Errors are checked in this order: the URL (step 1), then the method (step 2), then the headers (step 3).

### parse_response

```pseudocode
parse_response(data: Bytes) -> Response | HttpError
```

Parses raw HTTP response bytes into a structured `Response`.

**Parameters:**

| Name | Type | Required | Description |
|---|---|---|---|
| `data` | Bytes | yes | Raw HTTP response bytes (status line + headers + body) |

**Returns:** `Response` on success, `HttpError` on failure.

**Algorithm:**

1. Find the first `\r\n` to extract the status line. If not found, return `InvalidResponse`.
2. Parse the status line: `HTTP/1.x SP status-code SP reason-phrase`. The version MUST be exactly `HTTP/1.0` or `HTTP/1.1` (case-sensitive); `HTTP/1.2`, `HTTP/0.9`, `HTTP/2.0` and `http/1.1` are `InvalidResponse`. The status code MUST be exactly three ASCII digits and in the range 100-599 (`099` and `600` are `InvalidResponse`; `100` and `599` are valid).
   The reason phrase extends to the end of the line and MAY be empty. There is no leading whitespace before the version. A 1xx status line is parsed like any other; `parse_response` does not skip interim responses.
3. Parse headers: read lines until an empty line (`\r\n\r\n`). If the data ends before that empty line, return `InvalidResponse`. For each header line:
   a. If a line starts with SP or HTAB, it is an obsolete line folding continuation (RFC 9112 Section 5.2). Append its trimmed value to the previous header's value with a single space.
   b. Otherwise split on the first `:` to get the field name and value. A line with no `:`, an empty field name, or whitespace between the field name and the `:` is `InvalidResponse`.
   c. Trim OWS (SP and HTAB) from the field value.
   d. Normalize the field name to lowercase.
4. Extract the body, which starts after the header terminator (`\r\n\r\n`), by the first rule that applies:
   a. The status is 100-199, 204 or 304: the body is empty. `Content-Length` and `Transfer-Encoding` are not read, whatever their values, and bytes after the header terminator are ignored (RFC 9112 Section 6.3).
   b. A `Transfer-Encoding` header is present: there MUST be exactly one, its trimmed value MUST be `chunked` (case-insensitive), and there MUST be no `Content-Length` header; otherwise return `InvalidResponse`. Any other coding (`gzip`, `gzip, chunked`, `chunked, chunked`) is refused, since this client could not give the caller the body. Decode the chunked body (step 5).
   c. A `Content-Length` header is present: there MUST be exactly one, and its trimmed value MUST be one or more ASCII digits (`abc`, `-1`, `5, 5` and an empty value are `InvalidResponse`). Several `Content-Length` headers are `InvalidResponse`, even with equal values. The body is the first N bytes after the header terminator, where N is the value. If fewer than N bytes follow, return `InvalidResponse` (a truncated body); bytes beyond N are ignored.
   d. Neither: the body is all remaining bytes (possibly none).
5. Chunked decoding: repeat: read a size line (one or more hex digits, either case, optionally followed by `;` and an extension that is ignored, then CRLF); read that many bytes of chunk data; require CRLF after the data. A size of `0` ends the body and is followed by zero or more trailer field lines, each read and discarded (they are not added to `headers` and their syntax is not checked), then an empty line (CRLF); data that ends before that empty line is `InvalidResponse`.
   A size that is not hex, chunk data shorter than its size, a missing CRLF after chunk data, or data that ends before the zero-size chunk (including no chunk at all) is `InvalidResponse`. Bytes after the final CRLF are ignored.
6. Return the `Response` with status, reason, headers, body (as `Bytes`), empty url, and 0 redirects.

## Behavioral Contracts

### request()

**MUST:**

1. `request()` MUST set the `Host` header on every request per RFC 9110 Section 7.2.
2. `request()` MUST follow redirects by default (up to 10 hops).
3. `request()` MUST change the method to GET (a `HEAD` request stays `HEAD`) and drop the body, `content-length` and `content-type` for 301, 302, and 303 redirects.
4. `request()` MUST preserve the method and body for 307 and 308 redirects.
5. `request()` MUST return `TooManyRedirects` if a redirect response is reached after `max_redirects` redirects were already followed (step 11c).
6. `request()` MUST return `Timeout` if the total request time exceeds `timeout_ms` (when set).
7. `request()` MUST verify TLS certificates by default.
8. `request()` MUST handle both `Content-Length` and `Transfer-Encoding: chunked` response bodies.
9. `request()` MUST reject status codes outside the range 100-599 as `InvalidResponse`.
10. `request()` MUST return `InvalidUrl` or `RequestBuildError` before opening any connection, so a bad header on an unreachable host is `RequestBuildError`.
11. `request()` MUST return `ConnectionFailed` (not `TlsError`) when the TCP connection to an `https` URL cannot be opened.
12. `request()` MUST return `TlsError` when the TLS handshake or certificate verification fails and `verify_tls` is true.
13. `request()` MUST return `InvalidResponse` when the connection closes before the body promised by `Content-Length` or chunked framing is complete.
14. `request()` MUST follow only 301, 302, 303, 307 and 308 responses that have a `Location`, and MUST return any other 3xx response (300, 304, 305, 306) as the response.
15. `request()` MUST check, in order: `Location` present, redirect limit, then the validity of the new URL (so a limit of 0 with an invalid `Location` is `TooManyRedirects`, and an invalid `Location` below the limit is `InvalidUrl`).
16. `request()` MUST drop `Authorization` and a caller-supplied `Host` when a redirect changes the origin, MUST keep them when it does not, and MUST NOT refuse a redirect from `https` to `http`.
17. `request()` MUST give the redirect target the fragment of the current URL when its `Location` has none.
18. `request()` MUST return an empty body for a response to `HEAD` and for 101, 204 and 304 responses, and MUST skip interim 1xx responses other than 101 and read the next response.
19. `request()` MUST treat `timeout_ms` as one deadline over the whole call, redirects included.
20. `request()` MUST return `InvalidResponse` when the connection closes cleanly before any response byte arrives.

**SHOULD:**

1. `request()` SHOULD send a `User-Agent` header.
2. `request()` SHOULD send an `Accept: */*` header when none is provided.
3. `request()` SHOULD close the connection after the response is received (HTTP/1.1 `Connection: close`).
4. `request()` SHOULD handle `Connection: close` from the server by not reusing the connection.
5. `request()` SHOULD decode `Content-Encoding: gzip` and `Content-Encoding: deflate` response bodies when the platform supports it.

**MAY:**

1. `request()` MAY implement connection pooling and keep-alive for performance.
2. `request()` MAY support HTTP/2 via ALPN negotiation.
3. `request()` MAY impose a default timeout if none is specified.

### build_request()

**MUST:**

1. `build_request()` MUST set the `Host` header from the URL.
2. `build_request()` MUST set `Content-Length` when a body is present.
3. `build_request()` MUST return `InvalidUrl` for URLs without `http` or `https` scheme.
4. `build_request()` MUST normalize header names to lowercase.
5. `build_request()` MUST return `RequestBuildError` for a method that is not a token, a header name that is not a non-empty token, or a header value containing CR, LF or NUL. It MUST NOT sanitize such input.
6. `build_request()` MUST return `InvalidUrl` for a URL with an empty host or a port above 65535 or non-numeric, in addition to a wrong scheme. An empty port (`http://h:/`) is valid and means no port.
7. `build_request()` MUST check the URL before the method and the method before the headers.
8. `build_request()` MUST store caller header values exactly as given, without trimming.

**SHOULD:**

1. `build_request()` SHOULD set a default `Content-Type` when a body is present and none is provided.
2. `build_request()` SHOULD not overwrite headers explicitly provided by the caller.

### parse_response()

**MUST:**

1. `parse_response()` MUST accept both HTTP/1.0 and HTTP/1.1 responses.
2. `parse_response()` MUST normalize header names to lowercase.
3. `parse_response()` MUST trim OWS from header values.
4. `parse_response()` MUST return `InvalidResponse` for malformed status lines, including a version other than `HTTP/1.0` or `HTTP/1.1` and a status code that is not three digits in the range 100-599.
5. `parse_response()` MUST handle chunked transfer encoding, and MUST return `InvalidResponse` for malformed chunk framing.
6. `parse_response()` MUST return `InvalidResponse` when fewer bytes follow the headers than `Content-Length` declares, when a `Content-Length` value is not all digits, or when there is more than one `Content-Length` header.
7. `parse_response()` MUST return `InvalidResponse` for a header line with no colon, an empty field name, or whitespace before the colon, and for a header block not ended by an empty line.
8. `parse_response()` MUST return `InvalidResponse` when `Transfer-Encoding` and `Content-Length` are both present, and when `Transfer-Encoding` is anything but one `chunked`.
9. `parse_response()` MUST unfold obsolete line folding into a single SP (RFC 9112 Section 5.2).
10. `parse_response()` MUST read and discard chunked trailer fields (after the zero-size chunk, up to the empty line) without adding them to `headers`.
11. `parse_response()` MUST return an empty body for a 1xx, 204 or 304 response, whatever its `Content-Length` or `Transfer-Encoding` say.

**SHOULD:**

1. `parse_response()` SHOULD accept bare `\n` line endings in addition to `\r\n` for robustness.

## Edge Cases

- **Default port omission in Host header.** Port 80 for HTTP and 443 for HTTPS MUST be omitted from the `Host` header. Non-default ports MUST be included (e.g., `Host: example.com:8080`).
- **301/302 method change.** Historically, browsers changed POST to GET on 301/302 redirects even though the RFCs originally said not to. RFC 9110 now codifies this behavior for 301/302/303. Only 307/308 guarantee method preservation.
- **Redirect loops.** A chain like A -> B -> A is a redirect loop. The `max_redirects` limit prevents infinite loops but implementations SHOULD also detect exact URL cycles and return `TooManyRedirects` early.
- **Empty reason phrase.** HTTP/1.1 allows an empty reason phrase (e.g., `HTTP/1.1 200 \r\n`). Implementations MUST accept this.
- **Header name case.** RFC 9110 Section 5.1 says field names are case-insensitive. Always normalize to lowercase for storage and lookup.
- **Duplicate headers.** Multiple headers with the same name are valid (e.g., `Set-Cookie`). They MUST be preserved as separate entries, not merged, unless the field is defined as a comma-separated list.
- **Ambiguous framing.** A response with both `Transfer-Encoding` and `Content-Length`, with several `Content-Length` headers (equal or not), or with a transfer coding other than one `chunked` is `InvalidResponse`. RFC 9112 Section 6.3 says that the first ought to be handled as an error, since it can be an attempt at request smuggling or response splitting: a proxy and a client that choose different framings do not see the same message.
- **Request body on GET/HEAD.** While RFC 9110 does not forbid a body on GET requests, many servers ignore it. Implementations SHOULD allow it but callers should be aware of server behavior.
- **Connection close after response.** When the server sends `Connection: close`, the client MUST NOT reuse the connection.
- **100 Continue and interim responses.** `request()` discards a 1xx response other than 101 and reads the next response on the connection, so `100 Continue` then `200 OK` returns the 200. `parse_response` does not skip: it returns a 1xx as a normal response.
- **HTTPS certificate validation.** Certificate verification MUST be enabled by default. Disabling it (`verify_tls: false`) should only be used for development/testing.
- **Large response bodies.** Implementations SHOULD support streaming or set reasonable memory limits for response bodies. A response with `Content-Length: 10000000000` should not allocate 10GB upfront.
- **Header injection.** Header values MUST NOT contain CR or LF, and header names MUST be tokens. `build_request` MUST reject such input with `RequestBuildError`; sanitizing (stripping the characters and continuing) is not permitted. CR alone, LF alone and CRLF are each rejected, as is NUL. The same check applies to the method.
- **Content-Length mismatch.** A response whose body is shorter than its `Content-Length` is `InvalidResponse` (a truncated body); a longer one is read only up to `Content-Length` and the extra bytes are ignored. A non-numeric or negative `Content-Length`, or more than one `Content-Length` header, is `InvalidResponse`.
- **Status code range.** A status code below 100 or above 599 is `InvalidResponse` even when it is three digits (`099`, `600`, `999`). `100` and `599` are valid.
- **Port range.** In a URL, port 65535 is valid and 65536 is `InvalidUrl`.
- **Which redirects.** Only 301, 302, 303, 307 and 308 with a `Location` are followed. 300, 304, 305 and 306 are returned as the response even with a `Location`.
- **Method rewrite.** 301, 302 and 303 change every method except `HEAD` to GET, drop the body, and remove `content-length` and `content-type`. `HEAD` stays `HEAD`. 307 and 308 keep method, body and those headers.
- **Cross-origin redirects.** A different scheme, host or port drops `Authorization` and any caller `Host`; the same origin keeps both. `https` to `http` is followed, and drops `Authorization`.
- **Fragment.** A redirect target without a fragment inherits the current URL's fragment; one with its own fragment keeps it. A final response that was not redirected keeps the request URL's fragment.
- **Bodyless responses.** Responses to `HEAD`, and 101, 204 and 304 responses, have an empty body whatever their headers say. A 304 commonly states the length that a 200 would have. `parse_response` does not know the method, so it applies the rule by the status alone.
- **Redirect check order.** Missing `Location` returns the response; then the limit is checked; then the new URL is validated (an invalid `Location` is `InvalidUrl` only when below the limit).
- **Deadline.** `timeout_ms` is one deadline across connect, TLS and all hops.
- **Empty response.** A server that accepts the connection and closes it without sending a byte gives `InvalidResponse`.
- **Empty port.** `http://h:/` is valid and means no port.
- **Connection failures.** Connecting to a port where nothing listens (for example `127.0.0.1:1`) and resolving a name that cannot exist (the reserved TLD `.invalid`, RFC 6761) are both `ConnectionFailed`, for `http` and `https` URLs alike.
- **Error precedence.** See the table under `HttpError`: `InvalidUrl`, then `RequestBuildError`, then network errors.
- **Connection reset.** A reset in the middle of an exchange is `ConnectionFailed`, but it is an operating-system fault that no portable vector can cause, so no vector covers it. Every other `HttpError` variant has a vector: `TlsError`, `TooManyRedirects`, `Timeout` and `InvalidResponse` through `request()` use the scripted-network vectors (see Test Vectors).

## Implementation Notes

### Connection Management

Most implementations should delegate to the platform's networking stack (e.g., sockets, `std::net`, `java.net`). Key concerns:

- **DNS resolution** may return multiple addresses. Try each in order (happy eyeballs / RFC 8305 is ideal but not required).
- **TCP timeouts** should be separate from the overall request timeout. A common pattern: connect timeout = min(timeout_ms, 10000).
- **TLS** should use the platform's default trust store. Do not bundle certificates.

### Header Serialization

When serializing headers for the wire:

```
field-name ":" OWS field-value OWS CRLF
```

- Use `\r\n` (CRLF) line endings, not just `\n`.
- The space after `:` is optional but conventional.
- End the header section with an extra `\r\n`.

### Chunked Transfer Decoding

Chunked encoding format:

```
chunk-size (hex) CRLF
chunk-data CRLF
...
0 CRLF
[trailer-field CRLF] ...
CRLF
```

Read the hex size, read that many bytes of data, skip the trailing CRLF, repeat. A chunk size of `0` signals the end. Ignore chunk extensions (`;ext=value` after the size). After the `0` chunk, read and discard any trailer field lines up to the empty line.

### Redirect Security

When following redirects:

- Drop `Authorization` and a caller-supplied `Host` when the redirect target has a different origin (scheme, host or port), and keep them when it does not (step 11f).
- HTTPS-to-HTTP redirects are followed, never refused. They change the origin, so `Authorization` is dropped.
- The fragment of the current URL is inherited by a redirect target that has none (step 11c).

### Error Handling

Map platform-specific errors to `HttpError` variants:

- `ECONNREFUSED`, `ECONNRESET`, `EPIPE`, `EHOSTUNREACH`, `ENETUNREACH` -> `ConnectionFailed`. (A clean end of stream before any response byte is not an OS error: it is `InvalidResponse`.)
- `ETIMEDOUT` (including a connect that times out) and any expiry of the `timeout_ms` deadline -> `Timeout`
- TLS certificate errors -> `TlsError`
- DNS resolution failures -> `ConnectionFailed`

### Testing

Since `request()` requires a live server, integration tests should use a local HTTP server (e.g., bind to `127.0.0.1:0`). The `input.network` vectors (see Test Vectors) script a server for many of these cases; an implementation SHOULD also cover them by integration test:

- Basic GET/POST requests
- Redirect chains (301, 302, 303, 307, 308), including a chain of exactly `max_redirects` hops (succeeds) and one more (`TooManyRedirects`), and `max_redirects` of 0
- Timeout behavior
- `TlsError` for a self-signed certificate with `verify_tls` true, success with `verify_tls: false`, and `TlsError` for an `https` URL served by a plain-HTTP server
- Chunked responses
- A body shorter than `Content-Length` (`InvalidResponse`)
- Large headers and bodies

`build_request()` and `parse_response()` are pure functions and can be unit tested directly.

## References

- [RFC 9110 -- HTTP Semantics](https://www.rfc-editor.org/rfc/rfc9110.html) -- the governing specification for HTTP methods, status codes, headers, and content.
- [RFC 9112 -- HTTP/1.1](https://www.rfc-editor.org/rfc/rfc9112.html) -- the message syntax and connection management specification for HTTP/1.1.
- [RFC 9111 -- HTTP Caching](https://www.rfc-editor.org/rfc/rfc9111.html) -- caching semantics (out of scope but referenced for completeness).
- [RFC 8305 -- Happy Eyeballs v2](https://www.rfc-editor.org/rfc/rfc8305.html) -- algorithm for dual-stack connection establishment.
- [RFC 6125 -- Representation and Verification of Domain-Based Application Service Identity within Internet Public Key Infrastructure Using X.509 (PKIX) Certificates in the Context of Transport Layer Security (TLS)](https://www.rfc-editor.org/rfc/rfc6125.html) -- TLS certificate hostname verification.

## Test Vectors

Most vectors call one function with `input.args`. The `request()` vectors that carry an `input.network` key also script the server, as follows.

**`input.network`.** A list with one entry per TCP connection the code under test opens, in order: the first connection uses the first entry, the next connection (a redirect hop) the second, and so on.
The runner provides a scripted server on the loopback interface and routes every connection `request()` opens to it, whatever host and port the URL names (host names such as `a.test` and `b.test` are never resolved; the runner bypasses DNS, for example by injecting a transport or a resolver). The `Host` header and request target still come from the URL being requested.
The server reads the whole request (head and any body) before it answers. An entry is exactly one of:

- `{"respond": {"status": N, "headers": [[name, value], ...], "body": "text"}}` -- the server sends `HTTP/1.1 N` with an arbitrary reason phrase, the listed headers, a `content-length` header equal to the UTF-8 length of `body` unless the headers give one, and `connection: close`, then the body, then closes the connection. `headers` and `body` are optional (no headers, empty body).
- `{"respond_hex": "..."}` -- the server sends exactly these bytes (none, when the string is empty), then closes the connection cleanly.
- `{"fault": "refuse"}` -- the connection attempt fails as a refused connection and nothing is sent.
- `{"fault": "hang"}` -- the server accepts the connection, reads the request, sends nothing and keeps the connection open.

A `respond` or `respond_hex` entry may also carry `"delay_ms": N` (the server waits N milliseconds after reading the request before it sends anything) and `"cert"`. `cert` matters only when the URL is `https`:

- `"trusted"` (the default): the server completes a TLS handshake with a certificate that is valid for every host name used in the vectors (`a.test`, `b.test`, `c.test`, `example.com`) and that chains to the runner's test trust root, which the runner installs as the trust store the code under test uses for that run (this is what `verify_tls` true validates against).
- `"untrusted"`: the server completes the handshake with a self-signed certificate for the same names that does not chain to the test trust root.
- `"wrong-name"`: the server presents a certificate that chains to the test trust root but is valid only for the host name `other.test`, so it is valid for a request to `other.test` and for no other name used in the vectors.
- `"none"`: the server does not speak TLS and answers the ClientHello with plain HTTP bytes.

A connection past the end of the list gets a `500` response (no vector depends on this).

**Matching `expected.result` for a `network` vector** is by subset: every field present in `expected.result` MUST equal the actual value, and fields absent are not compared. The fields used are `status`, `url` (the final URL) and `redirects` of the `Response`, `body` (a `Body`, compared when present), and `sent`: the list, in order, of the requests the server received.
`sent` is compared as a whole list (same length and order), and each entry is compared by subset. An entry has `method`, `url` and `body`, where `url` is `http` or `https` (by whether the connection used TLS), then `://`, then the `Host` header, then the request target (no fragment), and `body` is the request body as UTF-8 text (the empty string for none).
An entry may also have `headers`, an object of lowercase header names to values that the server MUST have received exactly as given, and `headers_absent`, a list of lowercase header names the server MUST NOT have received. `expected.error` is compared as usual.

A runner that cannot script a server SHOULD skip every vector that carries `input.network`.

### build_request()

Headers in a result appear in the order the algorithm adds them: the caller's headers first (names lowercased), then `host`, `content-length`, `content-type`, `user-agent`, `accept`, `connection`, each only if the caller did not provide it. A `Bytes` body is hex-encoded, as in `parse_response`. A failing input gives `expected.error` and no result.

```test-vectors
{"id": "build-001", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/path"}}, "expected": {"result": {"method": "GET", "url": "https://example.com/path", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["basic"]}
{"id": "build-002", "function": "build_request", "input": {"args": {"method": "POST", "url": "https://example.com/api", "body": {"Text": "hello"}}}, "expected": {"result": {"method": "POST", "url": "https://example.com/api", "headers": [{"name": "host", "value": "example.com"}, {"name": "content-length", "value": "5"}, {"name": "content-type", "value": "text/plain; charset=utf-8"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": "hello"}}}, "tags": ["post-text"]}
{"id": "build-003", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com:8080/path"}}, "expected": {"result": {"method": "GET", "url": "https://example.com:8080/path", "headers": [{"name": "host", "value": "example.com:8080"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["non-default-port"]}
{"id": "build-004", "function": "build_request", "input": {"args": {"method": "PUT", "url": "http://example.com/resource", "body": {"Bytes": "deadbeef"}, "options": {"headers": [{"name": "authorization", "value": "Bearer tok123"}]}}}, "expected": {"result": {"method": "PUT", "url": "http://example.com/resource", "headers": [{"name": "authorization", "value": "Bearer tok123"}, {"name": "host", "value": "example.com"}, {"name": "content-length", "value": "4"}, {"name": "content-type", "value": "application/octet-stream"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Bytes": "deadbeef"}}}, "tags": ["put-bytes"]}
{"id": "build-005", "function": "build_request", "input": {"args": {"method": "DELETE", "url": "https://example.com/resource/42"}}, "expected": {"result": {"method": "DELETE", "url": "https://example.com/resource/42", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["delete"]}
{"id": "build-006", "function": "build_request", "input": {"args": {"method": "POST", "url": "https://example.com/api", "body": {"Text": "{\"key\":\"value\"}"}, "options": {"headers": [{"name": "content-type", "value": "application/json"}]}}}, "expected": {"result": {"method": "POST", "url": "https://example.com/api", "headers": [{"name": "content-type", "value": "application/json"}, {"name": "host", "value": "example.com"}, {"name": "content-length", "value": "15"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": "{\"key\":\"value\"}"}}}, "tags": ["custom-content-type"]}
{"id": "build-007", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com:443/path"}}, "expected": {"result": {"method": "GET", "url": "https://example.com:443/path", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["default-port"]}
{"id": "build-008", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://example.com:80/path"}}, "expected": {"result": {"method": "GET", "url": "http://example.com:80/path", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["default-port"]}
{"id": "build-009", "function": "build_request", "input": {"args": {"method": "PATCH", "url": "https://example.com/items/1", "body": {"Text": "partial"}}}, "expected": {"result": {"method": "PATCH", "url": "https://example.com/items/1", "headers": [{"name": "host", "value": "example.com"}, {"name": "content-length", "value": "7"}, {"name": "content-type", "value": "text/plain; charset=utf-8"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": "partial"}}}, "tags": ["patch"]}
{"id": "build-010", "function": "build_request", "input": {"args": {"method": "HEAD", "url": "https://example.com/"}}, "expected": {"result": {"method": "HEAD", "url": "https://example.com/", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["head"]}
{"id": "build-011", "function": "build_request", "input": {"args": {"method": "OPTIONS", "url": "https://example.com/"}}, "expected": {"result": {"method": "OPTIONS", "url": "https://example.com/", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["options"]}
{"id": "build-012", "function": "build_request", "input": {"args": {"method": "POST", "url": "https://example.com/upload", "body": {"Text": ""}}}, "expected": {"result": {"method": "POST", "url": "https://example.com/upload", "headers": [{"name": "host", "value": "example.com"}, {"name": "content-length", "value": "0"}, {"name": "content-type", "value": "text/plain; charset=utf-8"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": ""}}}, "tags": ["empty-body"]}
{"id": "build-013", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "X-Custom-Header", "value": "v"}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "x-custom-header", "value": "v"}, {"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["header-name-case"]}
{"id": "build-014", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com:8443/", "options": {"headers": [{"name": "Host", "value": "proxy.internal"}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com:8443/", "headers": [{"name": "host", "value": "proxy.internal"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["host-provided"]}
{"id": "build-015", "function": "build_request", "input": {"args": {"method": "POST", "url": "https://example.com/api", "body": {"Text": "hello"}, "options": {"headers": [{"name": "Content-Length", "value": "5"}, {"name": "Content-Type", "value": "text/csv"}]}}}, "expected": {"result": {"method": "POST", "url": "https://example.com/api", "headers": [{"name": "content-length", "value": "5"}, {"name": "content-type", "value": "text/csv"}, {"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": "hello"}}}, "tags": ["content-length-provided"]}
{"id": "build-016", "function": "build_request", "input": {"args": {"method": "POST", "url": "https://example.com/api", "body": {"Text": "caf\u00e9"}}}, "expected": {"result": {"method": "POST", "url": "https://example.com/api", "headers": [{"name": "host", "value": "example.com"}, {"name": "content-length", "value": "5"}, {"name": "content-type", "value": "text/plain; charset=utf-8"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": "caf\u00e9"}}}, "tags": ["utf8-length", "unicode"]}
{"id": "build-017", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://[::1]:8080/"}}, "expected": {"result": {"method": "GET", "url": "http://[::1]:8080/", "headers": [{"name": "host", "value": "[::1]:8080"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["ipv6", "non-default-port"]}
{"id": "build-018", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://[::1]/"}}, "expected": {"result": {"method": "GET", "url": "http://[::1]/", "headers": [{"name": "host", "value": "[::1]"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["ipv6", "default-port"]}
{"id": "build-019", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://example.com:65535/"}}, "expected": {"result": {"method": "GET", "url": "http://example.com:65535/", "headers": [{"name": "host", "value": "example.com:65535"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["port-limit", "last-valid"]}
{"id": "build-020", "function": "build_request", "input": {"args": {"method": "BREW", "url": "https://example.com/"}}, "expected": {"result": {"method": "BREW", "url": "https://example.com/", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["custom-method"]}
{"id": "build-021", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "a\tb"}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "x-a", "value": "a\tb"}, {"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["header-value-tab", "near-miss"]}
{"id": "build-022", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-empty", "value": ""}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "x-empty", "value": ""}, {"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["header-value-empty"]}
{"id": "build-023", "function": "build_request", "input": {"args": {"method": "PUT", "url": "https://example.com/blob", "body": {"Bytes": ""}}}, "expected": {"result": {"method": "PUT", "url": "https://example.com/blob", "headers": [{"name": "host", "value": "example.com"}, {"name": "content-length", "value": "0"}, {"name": "content-type", "value": "application/octet-stream"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Bytes": ""}}}, "tags": ["empty-bytes-body"]}
{"id": "build-024", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "User-Agent", "value": "my-agent/2"}, {"name": "Accept", "value": "application/json"}, {"name": "Connection", "value": "keep-alive"}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "user-agent", "value": "my-agent/2"}, {"name": "accept", "value": "application/json"}, {"name": "connection", "value": "keep-alive"}, {"name": "host", "value": "example.com"}], "body": "None"}}, "tags": ["defaults-not-overwritten"]}
{"id": "build-025", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/search?q=a+b&n=1"}}, "expected": {"result": {"method": "GET", "url": "https://example.com/search?q=a+b&n=1", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["query-string"]}
{"id": "build-026", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "body": {"Text": "x"}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "host", "value": "example.com"}, {"name": "content-length", "value": "1"}, {"name": "content-type", "value": "text/plain; charset=utf-8"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": {"Text": "x"}}}, "tags": ["get-with-body"]}
{"id": "build-027", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x.y_z~1!#$%&'*+^`|-", "value": "v"}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "x.y_z~1!#$%&'*+^`|-", "value": "v"}, {"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["header-name-token-chars"]}
{"id": "build-028", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-pad", "value": "  padded  "}]}}}, "expected": {"result": {"method": "GET", "url": "https://example.com/", "headers": [{"name": "x-pad", "value": "  padded  "}, {"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["header-value-not-trimmed"]}
{"id": "build-029", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://example.com:/path"}}, "expected": {"result": {"method": "GET", "url": "http://example.com:/path", "headers": [{"name": "host", "value": "example.com"}, {"name": "user-agent", "value": "canra-http-client/1.0"}, {"name": "accept", "value": "*/*"}, {"name": "connection", "value": "close"}], "body": "None"}}, "tags": ["empty-port"]}
```

```test-vectors
{"id": "build-err-001", "function": "build_request", "input": {"args": {"method": "GET", "url": ""}}, "expected": {"error": "InvalidUrl"}, "tags": ["empty-url"]}
{"id": "build-err-002", "function": "build_request", "input": {"args": {"method": "GET", "url": "ftp://example.com/file"}}, "expected": {"error": "InvalidUrl"}, "tags": ["wrong-scheme"]}
{"id": "build-err-003", "function": "build_request", "input": {"args": {"method": "GET", "url": "/relative/path"}}, "expected": {"error": "InvalidUrl"}, "tags": ["relative-url"]}
{"id": "build-err-004", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com:99999/path"}}, "expected": {"error": "InvalidUrl"}, "tags": ["bad-port"]}
{"id": "build-err-005", "function": "build_request", "input": {"args": {"method": "GET", "url": "not a url at all"}}, "expected": {"error": "InvalidUrl"}, "tags": ["garbage"]}
{"id": "build-err-006", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://example.com:65536/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "port-limit", "first-invalid"]}
{"id": "build-err-007", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "empty-host"]}
{"id": "build-err-008", "function": "build_request", "input": {"args": {"method": "GET", "url": "http:///path"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "empty-host"]}
{"id": "build-err-009", "function": "build_request", "input": {"args": {"method": "GET", "url": "//example.com/path"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "scheme-relative"]}
{"id": "build-err-010", "function": "build_request", "input": {"args": {"method": "GET", "url": "example.com/path"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "no-scheme"]}
{"id": "build-err-011", "function": "build_request", "input": {"args": {"method": "GET", "url": "http//example.com/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "near-miss", "missing-colon"]}
{"id": "build-err-012", "function": "build_request", "input": {"args": {"method": "GET", "url": "http:/example.com/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "near-miss", "one-slash"]}
{"id": "build-err-013", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://example.com:abc/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "port-not-numeric"]}
{"id": "build-err-014", "function": "build_request", "input": {"args": {"method": "GET", "url": "httpx://example.com/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "near-miss", "wrong-scheme"]}
{"id": "build-err-015", "function": "build_request", "input": {"args": {"method": "GET", "url": "file:///etc/passwd"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "wrong-scheme"]}
{"id": "build-err-016", "function": "build_request", "input": {"args": {"method": "GET", "url": "mailto:user@example.com"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "wrong-scheme"]}
{"id": "build-err-017", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "b\r\nInjected: 1"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-injection", "crlf"]}
{"id": "build-err-018", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "b\nInjected: 1"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-injection", "lf-only"]}
{"id": "build-err-019", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "b\rInjected: 1"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-injection", "cr-only"]}
{"id": "build-err-020", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "b\r\n\r\nGET /evil HTTP/1.1"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-injection", "request-smuggling"]}
{"id": "build-err-021", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "b\u0000c"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "nul-in-value"]}
{"id": "build-err-022", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a", "value": "\r\n"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-injection", "only-crlf"]}
{"id": "build-err-023", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x a", "value": "v"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-name", "space"]}
{"id": "build-err-024", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x:a", "value": "v"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-name", "colon"]}
{"id": "build-err-025", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "", "value": "v"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-name", "empty"]}
{"id": "build-err-026", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-a\r\nInjected", "value": "v"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-name", "crlf"]}
{"id": "build-err-027", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x(a)", "value": "v"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-name", "non-token-char"]}
{"id": "build-err-028", "function": "build_request", "input": {"args": {"method": "GET", "url": "https://example.com/", "options": {"headers": [{"name": "x-ok", "value": "1"}, {"name": "x-bad", "value": "1\r\nX: 2"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "second-header-bad"]}
{"id": "build-err-029", "function": "build_request", "input": {"args": {"method": "GE T", "url": "https://example.com/"}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "method", "space"]}
{"id": "build-err-030", "function": "build_request", "input": {"args": {"method": "", "url": "https://example.com/"}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "method", "empty"]}
{"id": "build-err-031", "function": "build_request", "input": {"args": {"method": "GET\r\nHost: evil", "url": "https://example.com/"}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "method", "crlf"]}
{"id": "build-err-032", "function": "build_request", "input": {"args": {"method": "ge:t", "url": "https://example.com/"}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "method", "colon"]}
{"id": "build-err-033", "function": "build_request", "input": {"args": {"method": "GET/", "url": "https://example.com/"}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "method", "slash"]}
{"id": "build-err-034", "function": "build_request", "input": {"args": {"method": "GE T", "url": "ftp://example.com/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["precedence", "url-before-method"]}
{"id": "build-err-035", "function": "build_request", "input": {"args": {"method": "GET", "url": "http://", "options": {"headers": [{"name": "x-a", "value": "b\r\nX: y"}]}}}, "expected": {"error": "InvalidUrl"}, "tags": ["precedence", "url-before-header"]}
```

### parse_response()

Input is `data_hex` (the bytes of `data`, hex-encoded); a `Bytes` body in a result is hex-encoded too.

```test-vectors
{"id": "parse-001", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20350d0a436f6e74656e742d547970653a20746578742f706c61696e0d0a0d0a68656c6c6f"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "content-length", "value": "5"}, {"name": "content-type", "value": "text/plain"}], "body": {"Bytes": "68656c6c6f"}, "url": "", "redirects": 0}}, "tags": ["basic-200"]}
{"id": "parse-002", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120343034204e6f7420466f756e640d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}}, "expected": {"result": {"status": 404, "reason": "Not Found", "headers": [{"name": "content-length", "value": "0"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["404"]}
{"id": "parse-003", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3020333031204d6f766564205065726d616e656e746c790d0a4c6f636174696f6e3a2068747470733a2f2f6578616d706c652e636f6d2f6e65770d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}}, "expected": {"result": {"status": 301, "reason": "Moved Permanently", "headers": [{"name": "location", "value": "https://example.com/new"}, {"name": "content-length", "value": "0"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["redirect"]}
{"id": "parse-004", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": "68656c6c6f"}, "url": "", "redirects": 0}}, "tags": ["chunked"]}
{"id": "parse-005", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323034204e6f20436f6e74656e740d0a0d0a"}}, "expected": {"result": {"status": 204, "reason": "No Content", "headers": [], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["no-body"]}
{"id": "parse-007", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a582d437573746f6d3a202076616c756520200d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "x-custom", "value": "value"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["trim-ows"]}
{"id": "parse-008", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5365742d436f6f6b69653a20613d310d0a5365742d436f6f6b69653a20623d320d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "set-cookie", "value": "a=1"}, {"name": "set-cookie", "value": "b=2"}, {"name": "content-length", "value": "0"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["duplicate-headers"]}
{"id": "parse-009", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a2031330d0a0d0a48656c6c6f2c20776f726c6421"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "content-length", "value": "13"}], "body": {"Bytes": "48656c6c6f2c20776f726c6421"}, "url": "", "redirects": 0}}, "tags": ["content-length"]}
{"id": "parse-011", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030200d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "", "headers": [{"name": "content-length", "value": "0"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["empty-reason"]}
{"id": "parse-012", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20320d0a0d0a68656c6c6f"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "content-length", "value": "2"}], "body": {"Bytes": "6865"}, "url": "", "redirects": 0}}, "tags": ["content-length", "extra-bytes-ignored"]}
{"id": "parse-014", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a353b6578743d310d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": "68656c6c6f"}, "url": "", "redirects": 0}}, "tags": ["chunked", "chunk-extension"]}
{"id": "parse-015", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a360d0a20776f726c640d0a300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": "68656c6c6f20776f726c64"}, "url": "", "redirects": 0}}, "tags": ["chunked", "multi-chunk"]}
{"id": "parse-016", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a410d0a303132333435363738390d0a300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": "30313233343536373839"}, "url": "", "redirects": 0}}, "tags": ["chunked", "hex-size-uppercase"]}
{"id": "parse-017", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["chunked", "empty-body"]}
{"id": "parse-018", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a582d413a20610d0a20620d0a09630d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "x-a", "value": "a b c"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["obs-fold"]}
{"id": "parse-019", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e312035393920437573746f6d0d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}}, "expected": {"result": {"status": 599, "reason": "Custom", "headers": [{"name": "content-length", "value": "0"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["status-limit", "last-valid"]}
{"id": "parse-020", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e312031303020436f6e74696e75650d0a0d0a"}}, "expected": {"result": {"status": 100, "reason": "Continue", "headers": [], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["status-limit", "first-valid", "interim"]}
{"id": "parse-021", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3020323030204f4b0d0a0d0a616263"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [], "body": {"Bytes": "616263"}, "url": "", "redirects": 0}}, "tags": ["http10", "body-until-close"]}
{"id": "parse-022", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a582d413a20612020620d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "x-a", "value": "a  b"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["header-internal-whitespace"]}
{"id": "parse-023", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a582d456d7074793a0d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "x-empty", "value": ""}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["header-empty-value"]}
{"id": "parse-024", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a4c6f636174696f6e3a20687474703a2f2f6578616d706c652e636f6d3a38302f780d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "location", "value": "http://example.com:80/x"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["header-colon-in-value"]}
{"id": "parse-025", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a434f4e54454e542d545950453a20746578742f706c61696e0d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "content-type", "value": "text/plain"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["header-name-case"]}
{"id": "parse-026", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a582d543a0976090d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "x-t", "value": "v"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["trim-ows", "tab"]}
{"id": "parse-027", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20340d0a0d0a00ff100d"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "content-length", "value": "4"}], "body": {"Bytes": "00ff100d"}, "url": "", "redirects": 0}}, "tags": ["binary-body"]}
{"id": "parse-028", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a0d0a6c696e65310d0a0d0a6c696e6532"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [], "body": {"Bytes": "6c696e65310d0a0d0a6c696e6532"}, "url": "", "redirects": 0}}, "tags": ["body-until-close", "blank-line-in-body"]}
{"id": "parse-029", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a582d547261696c65723a20760d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": "68656c6c6f"}, "url": "", "redirects": 0}}, "tags": ["chunked", "trailer-ignored"]}
{"id": "parse-030", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a582d413a20310d0a582d423a20320d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": "68656c6c6f"}, "url": "", "redirects": 0}}, "tags": ["chunked", "trailers-ignored", "not-in-headers"]}
{"id": "parse-031", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323034204e6f20436f6e74656e740d0a436f6e74656e742d4c656e6774683a20350d0a0d0a"}}, "expected": {"result": {"status": 204, "reason": "No Content", "headers": [{"name": "content-length", "value": "5"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["bodyless", "204"]}
{"id": "parse-032", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323034204e6f20436f6e74656e740d0a436f6e74656e742d4c656e6774683a20350d0a0d0a68656c6c6f"}}, "expected": {"result": {"status": 204, "reason": "No Content", "headers": [{"name": "content-length", "value": "5"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["bodyless", "204", "trailing-bytes"]}
{"id": "parse-033", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120333034204e6f74204d6f6469666965640d0a436f6e74656e742d4c656e6774683a20350d0a0d0a"}}, "expected": {"result": {"status": 304, "reason": "Not Modified", "headers": [{"name": "content-length", "value": "5"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["bodyless", "304"]}
{"id": "parse-034", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120333034204e6f74204d6f6469666965640d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a"}}, "expected": {"result": {"status": 304, "reason": "Not Modified", "headers": [{"name": "transfer-encoding", "value": "chunked"}], "body": {"Bytes": ""}, "url": "", "redirects": 0}}, "tags": ["bodyless", "304", "chunked"]}
{"id": "parse-035", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a204368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"result": {"status": 200, "reason": "OK", "headers": [{"name": "transfer-encoding", "value": "Chunked"}], "body": {"Bytes": "68656c6c6f"}, "url": "", "redirects": 0}}, "tags": ["chunked", "coding-case"]}
```

```test-vectors
{"id": "parse-err-001", "function": "parse_response", "input": {"args": {"data_hex": ""}}, "expected": {"error": "InvalidResponse"}, "tags": ["empty"]}
{"id": "parse-err-002", "function": "parse_response", "input": {"args": {"data_hex": "6e6f7420687474700d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["not-http"]}
{"id": "parse-err-003", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e31200d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["missing-status-code"]}
{"id": "parse-err-004", "function": "parse_response", "input": {"args": {"data_hex": "485454502f322e3020323030204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["wrong-version"]}
{"id": "parse-err-005", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e312036303020"}}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-status-code"]}
{"id": "parse-err-006", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a2031300d0a0d0a68656c6c6f"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "truncated-body"]}
{"id": "parse-err-007", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20360d0a0d0a68656c6c6f"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "one-byte-short"]}
{"id": "parse-err-008", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20310d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "body-missing"]}
{"id": "parse-err-009", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a206162630d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "not-numeric"]}
{"id": "parse-err-010", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a202d310d0a0d0a78"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "negative"]}
{"id": "parse-err-011", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20310d0a436f6e74656e742d4c656e6774683a20320d0a0d0a78"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "conflicting"]}
{"id": "parse-err-012", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a7a7a0d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "bad-size"]}
{"id": "parse-err-013", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "truncated-chunk"]}
{"id": "parse-err-014", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "missing-last-chunk"]}
{"id": "parse-err-015", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f5858300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "missing-chunk-crlf"]}
{"id": "parse-err-016", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "no-chunks"]}
{"id": "parse-err-017", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a582d543a20760d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "unterminated-trailer"]}
{"id": "parse-err-018", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a4e6f436f6c6f6e486572650d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "header", "no-colon"]}
{"id": "parse-err-019", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a582d41203a20310d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "header", "space-before-colon"]}
{"id": "parse-err-020", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a3a20310d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "header", "empty-name"]}
{"id": "parse-err-021", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20300d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "header", "unterminated-header-block"]}
{"id": "parse-err-022", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a2030"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "header", "unterminated-header-line"]}
{"id": "parse-err-023", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3220323030204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "version", "near-miss"]}
{"id": "parse-err-024", "function": "parse_response", "input": {"args": {"data_hex": "485454502f302e3920323030204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "version"]}
{"id": "parse-err-025", "function": "parse_response", "input": {"args": {"data_hex": "687474702f312e3120323030204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "version", "lowercase"]}
{"id": "parse-err-026", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e31203230204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-code", "two-digits"]}
{"id": "parse-err-027", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e312032303030204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-code", "four-digits"]}
{"id": "parse-err-028", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120616263204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-code", "not-numeric"]}
{"id": "parse-err-029", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120303939204c6f770d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-limit", "first-invalid-low"]}
{"id": "parse-err-030", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e312036303020486967680d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-limit", "first-invalid-high"]}
{"id": "parse-err-031", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e312039393920486967680d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-limit", "high"]}
{"id": "parse-err-032", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e310d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-line", "only-version"]}
{"id": "parse-err-033", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-line", "no-line-terminator"]}
{"id": "parse-err-034", "function": "parse_response", "input": {"args": {"data_hex": "20485454502f312e3120323030204f4b0d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "status-line", "leading-space"]}
{"id": "parse-err-035", "function": "parse_response", "input": {"args": {"data_hex": "0001020d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "binary-garbage"]}
{"id": "parse-err-036", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a436f6e74656e742d4c656e6774683a2039390d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "content-length", "both-framings"]}
{"id": "parse-err-037", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20350d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "chunked", "content-length", "both-framings"]}
{"id": "parse-err-038", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a20677a69702c206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "transfer-coding"]}
{"id": "parse-err-039", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a20677a69700d0a0d0a68656c6c6f"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "transfer-coding"]}
{"id": "parse-err-040", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65642c206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "transfer-coding", "chunked-twice"]}
{"id": "parse-err-041", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "transfer-coding", "chunked-twice"]}
{"id": "parse-err-042", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20350d0a436f6e74656e742d4c656e6774683a20350d0a0d0a68656c6c6f"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "repeated-equal"]}
{"id": "parse-err-043", "function": "parse_response", "input": {"args": {"data_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20352c20350d0a0d0a68656c6c6f"}}, "expected": {"error": "InvalidResponse"}, "tags": ["reject", "content-length", "list"]}
```

### request()

The vectors in this block have no `input.network`: they cover what is decided before or at the connection, and need no scripted server. `InvalidUrl`, `RequestBuildError` (and that it wins over `ConnectionFailed`), and `ConnectionFailed` for a closed local port (`127.0.0.1:1`) and for the reserved `.invalid` TLD, which never resolves, are all run against the machine's own loopback and resolver.

```test-vectors
{"id": "req-err-001", "function": "request", "input": {"args": {"method": "GET", "url": "ftp://example.com/file"}}, "expected": {"error": "InvalidUrl"}, "tags": ["wrong-scheme"]}
{"id": "req-err-002", "function": "request", "input": {"args": {"method": "GET", "url": ""}}, "expected": {"error": "InvalidUrl"}, "tags": ["empty-url"]}
{"id": "req-err-003", "function": "request", "input": {"args": {"method": "GET", "url": "http://"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "empty-host"]}
{"id": "req-err-004", "function": "request", "input": {"args": {"method": "GET", "url": "file:///etc/passwd"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "wrong-scheme"]}
{"id": "req-err-005", "function": "request", "input": {"args": {"method": "GET", "url": "http://example.com:65536/"}}, "expected": {"error": "InvalidUrl"}, "tags": ["invalid", "port-limit", "first-invalid"]}
{"id": "req-err-006", "function": "request", "input": {"args": {"method": "GET", "url": "http://127.0.0.1:1/", "options": {"headers": [{"name": "x-a", "value": "b\r\nInjected: 1"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-injection", "precedence", "build-before-connect"]}
{"id": "req-err-007", "function": "request", "input": {"args": {"method": "GE T", "url": "http://127.0.0.1:1/"}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "method", "precedence", "build-before-connect"]}
{"id": "req-err-008", "function": "request", "input": {"args": {"method": "GET", "url": "ftp://127.0.0.1:1/", "options": {"headers": [{"name": "x-a", "value": "b\r\nInjected: 1"}]}}}, "expected": {"error": "InvalidUrl"}, "tags": ["precedence", "url-before-header"]}
{"id": "req-err-009", "function": "request", "input": {"args": {"method": "POST", "url": "http://127.0.0.1:1/", "body": {"Text": "x"}, "options": {"headers": [{"name": "x a", "value": "v"}]}}}, "expected": {"error": "RequestBuildError"}, "tags": ["reject", "header-name", "precedence"]}
{"id": "req-conn-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://127.0.0.1:1/"}}, "expected": {"error": "ConnectionFailed"}, "tags": ["connection-refused"]}
{"id": "req-conn-002", "function": "request", "input": {"args": {"method": "POST", "url": "http://127.0.0.1:1/", "body": {"Text": "data"}}}, "expected": {"error": "ConnectionFailed"}, "tags": ["connection-refused", "with-body"]}
{"id": "req-conn-003", "function": "request", "input": {"args": {"method": "GET", "url": "https://127.0.0.1:1/"}}, "expected": {"error": "ConnectionFailed"}, "tags": ["connection-refused", "https", "not-tls-error"]}
{"id": "req-conn-004", "function": "request", "input": {"args": {"method": "GET", "url": "http://nonexistent.invalid/"}}, "expected": {"error": "ConnectionFailed"}, "tags": ["dns-failure"]}
{"id": "req-conn-005", "function": "request", "input": {"args": {"method": "GET", "url": "https://nonexistent.invalid/"}}, "expected": {"error": "ConnectionFailed"}, "tags": ["dns-failure", "https", "not-tls-error"]}
```

### request() with a scripted network

Each vector below carries `input.network` (see the intro of this section).
They cover the redirect limit (10 hops and `max_redirects` 0 and 2, each at the last valid chain and one hop longer), redirect loops, `follow_redirects` false, a missing `Location`, and relative and absolute `Location` values.
They also cover which 3xx statuses are followed (300, 304 and 305 are not), the method, body and header rules for 301, 302, 303, 307 and 308 (including `HEAD` and a non-POST 301), `Authorization` and `Host` across origins, `https` to `http` redirects, and fragment inheritance.
The rest cover bodyless responses (HEAD, 204, 304, `100 Continue` then 200), the order of redirect checks, one deadline across hops, an empty response, `TlsError` (untrusted and wrong-name certificates), `verify_tls` false, `Timeout`, and `InvalidResponse` through `request()`.

```test-vectors
{"id": "net-redirect-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}}, {"respond": {"status": 302, "headers": [["location", "/r2"]]}}, {"respond": {"status": 302, "headers": [["location", "/r3"]]}}, {"respond": {"status": 302, "headers": [["location", "/r4"]]}}, {"respond": {"status": 302, "headers": [["location", "/r5"]]}}, {"respond": {"status": 302, "headers": [["location", "/r6"]]}}, {"respond": {"status": 302, "headers": [["location", "/r7"]]}}, {"respond": {"status": 302, "headers": [["location", "/r8"]]}}, {"respond": {"status": 302, "headers": [["location", "/r9"]]}}, {"respond": {"status": 302, "headers": [["location", "/r10"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/r10", "redirects": 10, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}, {"method": "GET", "url": "http://a.test/r1", "body": ""}, {"method": "GET", "url": "http://a.test/r2", "body": ""}, {"method": "GET", "url": "http://a.test/r3", "body": ""}, {"method": "GET", "url": "http://a.test/r4", "body": ""}, {"method": "GET", "url": "http://a.test/r5", "body": ""}, {"method": "GET", "url": "http://a.test/r6", "body": ""}, {"method": "GET", "url": "http://a.test/r7", "body": ""}, {"method": "GET", "url": "http://a.test/r8", "body": ""}, {"method": "GET", "url": "http://a.test/r9", "body": ""}, {"method": "GET", "url": "http://a.test/r10", "body": ""}]}}, "tags": ["redirect-limit", "last-valid"]}
{"id": "net-redirect-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}}, {"respond": {"status": 302, "headers": [["location", "/r2"]]}}, {"respond": {"status": 302, "headers": [["location", "/r3"]]}}, {"respond": {"status": 302, "headers": [["location", "/r4"]]}}, {"respond": {"status": 302, "headers": [["location", "/r5"]]}}, {"respond": {"status": 302, "headers": [["location", "/r6"]]}}, {"respond": {"status": 302, "headers": [["location", "/r7"]]}}, {"respond": {"status": 302, "headers": [["location", "/r8"]]}}, {"respond": {"status": 302, "headers": [["location", "/r9"]]}}, {"respond": {"status": 302, "headers": [["location", "/r10"]]}}, {"respond": {"status": 302, "headers": [["location", "/r11"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "TooManyRedirects"}, "tags": ["redirect-limit", "first-invalid"]}
{"id": "net-redirect-003", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"max_redirects": 2}}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}}, {"respond": {"status": 302, "headers": [["location", "/r2"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/r2", "redirects": 2, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}, {"method": "GET", "url": "http://a.test/r1", "body": ""}, {"method": "GET", "url": "http://a.test/r2", "body": ""}]}}, "tags": ["redirect-limit", "last-valid", "option"]}
{"id": "net-redirect-004", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"max_redirects": 2}}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}}, {"respond": {"status": 302, "headers": [["location", "/r2"]]}}, {"respond": {"status": 302, "headers": [["location", "/r3"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "TooManyRedirects"}, "tags": ["redirect-limit", "first-invalid", "option"]}
{"id": "net-redirect-005", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"max_redirects": 0}}, "network": [{"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["redirect-limit", "zero", "no-redirect"]}
{"id": "net-redirect-006", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"max_redirects": 0}}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "TooManyRedirects"}, "tags": ["redirect-limit", "zero", "first-invalid"]}
{"id": "net-redirect-007", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}, {"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}, {"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}, {"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}, {"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}, {"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}, {"respond": {"status": 302, "headers": [["location", "http://b.test/b"]]}}, {"respond": {"status": 302, "headers": [["location", "http://a.test/start"]]}}]}, "expected": {"error": "TooManyRedirects"}, "tags": ["redirect-loop"]}
{"id": "net-redirect-008", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"follow_redirects": false}}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 302, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["follow-redirects-false"]}
{"id": "net-redirect-009", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "body": "no location"}}]}, "expected": {"result": {"status": 302, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["location-missing"]}
{"id": "net-redirect-010", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/dir/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "/next"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/next", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/dir/start", "body": ""}, {"method": "GET", "url": "http://a.test/next", "body": ""}]}}, "tags": ["location-absolute-path"]}
{"id": "net-redirect-011", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/dir/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "other"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/dir/other", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/dir/start", "body": ""}, {"method": "GET", "url": "http://a.test/dir/other", "body": ""}]}}, "tags": ["location-relative"]}
{"id": "net-redirect-012", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "http://b.test/there"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://b.test/there", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}, {"method": "GET", "url": "http://b.test/there", "body": ""}]}}, "tags": ["location-other-host"]}
{"id": "net-method-301", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 301, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data"}, {"method": "GET", "url": "http://a.test/new", "body": ""}]}}, "tags": ["method-change", "body-dropped"]}
{"id": "net-method-302", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 302, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data"}, {"method": "GET", "url": "http://a.test/new", "body": ""}]}}, "tags": ["method-change", "body-dropped"]}
{"id": "net-method-303", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 303, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data"}, {"method": "GET", "url": "http://a.test/new", "body": ""}]}}, "tags": ["method-change", "body-dropped"]}
{"id": "net-method-307", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 307, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data"}, {"method": "POST", "url": "http://a.test/new", "body": "data"}]}}, "tags": ["method-preserved", "body-preserved"]}
{"id": "net-method-308", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 308, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data"}, {"method": "POST", "url": "http://a.test/new", "body": "data"}]}}, "tags": ["method-preserved", "body-preserved"]}
{"id": "net-method-303-put", "function": "request", "input": {"args": {"method": "PUT", "url": "http://a.test/old", "body": {"Text": "d"}}, "network": [{"respond": {"status": 303, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "PUT", "url": "http://a.test/old", "body": "d"}, {"method": "GET", "url": "http://a.test/new", "body": ""}]}}, "tags": ["method-change", "body-dropped"]}
{"id": "net-redirect-013", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 307, "headers": [["location", "/n1"]]}}, {"respond": {"status": 302, "headers": [["location", "/n2"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/n2", "redirects": 2, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data"}, {"method": "POST", "url": "http://a.test/n1", "body": "data"}, {"method": "GET", "url": "http://a.test/n2", "body": ""}]}}, "tags": ["method-chain"]}
{"id": "net-conn-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "/next"]]}}, {"fault": "refuse"}]}, "expected": {"error": "ConnectionFailed"}, "tags": ["connection-refused", "mid-redirect"]}
{"id": "net-tls-001", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/"}, "network": [{"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "https://a.test/", "redirects": 0, "sent": [{"method": "GET", "url": "https://a.test/", "body": ""}]}}, "tags": ["tls", "trusted-cert"]}
{"id": "net-tls-002", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/"}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "untrusted"}]}, "expected": {"error": "TlsError"}, "tags": ["tls", "untrusted-cert"]}
{"id": "net-tls-003", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/"}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "none"}]}, "expected": {"error": "TlsError"}, "tags": ["tls", "plain-http-server"]}
{"id": "net-tls-004", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/", "options": {"verify_tls": false}}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "untrusted"}]}, "expected": {"result": {"status": 200, "url": "https://a.test/", "redirects": 0, "sent": [{"method": "GET", "url": "https://a.test/", "body": ""}]}}, "tags": ["tls", "verify-disabled"]}
{"id": "net-tls-005", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/", "options": {"verify_tls": true}}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "untrusted"}]}, "expected": {"result": {"status": 200, "url": "http://a.test/", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/", "body": ""}]}}, "tags": ["tls", "http-unaffected"]}
{"id": "net-tls-006", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/s"}, "network": [{"respond": {"status": 302, "headers": [["location", "https://a.test/t"]]}}, {"respond": {"status": 200, "body": "done"}, "cert": "untrusted"}]}, "expected": {"error": "TlsError"}, "tags": ["tls", "redirect-to-untrusted"]}
{"id": "net-timeout-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"timeout_ms": 300}}, "network": [{"fault": "hang"}]}, "expected": {"error": "Timeout"}, "tags": ["timeout"]}
{"id": "net-invalid-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120616263204f4b0d0a436f6e74656e742d4c656e6774683a20300d0a0d0a"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "status-code"]}
{"id": "net-invalid-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 600}}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "status-limit", "first-invalid-high"]}
{"id": "net-invalid-003", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a2031300d0a0d0a68656c6c6f"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "content-length", "truncated-body"]}
{"id": "net-invalid-004", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a7a7a0d0a"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "chunked", "bad-size"]}
{"id": "net-invalid-005", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "676172626167650d0a0d0a"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "not-http"]}
{"id": "net-ok-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}]}, "expected": {"result": {"status": 200, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["chunked"]}
{"id": "net-redirect-014", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 300, "headers": [["location", "/x"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 300, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["redirect-status", "300-not-followed"]}
{"id": "net-redirect-015", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 304, "headers": [["location", "/x"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 304, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}], "body": {"Bytes": ""}}}, "tags": ["redirect-status", "304-not-followed"]}
{"id": "net-redirect-016", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 305, "headers": [["location", "/x"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 305, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["redirect-status", "305-not-followed"]}
{"id": "net-method-head-303", "function": "request", "input": {"args": {"method": "HEAD", "url": "http://a.test/old"}, "network": [{"respond": {"status": 303, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "headers": [["content-length", "5"]]}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "HEAD", "url": "http://a.test/old", "body": ""}, {"method": "HEAD", "url": "http://a.test/new", "body": ""}], "body": {"Bytes": ""}}}, "tags": ["method-head-stays-head", "bodyless"]}
{"id": "net-method-303-headers", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 303, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data", "headers": {"content-length": "4", "content-type": "text/plain; charset=utf-8"}}, {"method": "GET", "url": "http://a.test/new", "body": "", "headers_absent": ["content-length", "content-type"]}]}}, "tags": ["method-change", "headers-dropped"]}
{"id": "net-method-307-headers", "function": "request", "input": {"args": {"method": "POST", "url": "http://a.test/old", "body": {"Text": "data"}}, "network": [{"respond": {"status": 307, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "POST", "url": "http://a.test/old", "body": "data", "headers": {"content-length": "4", "content-type": "text/plain; charset=utf-8"}}, {"method": "POST", "url": "http://a.test/new", "body": "data", "headers": {"content-length": "4", "content-type": "text/plain; charset=utf-8"}}]}}, "tags": ["method-preserved", "headers-kept"]}
{"id": "net-method-301-put", "function": "request", "input": {"args": {"method": "PUT", "url": "http://a.test/old", "body": {"Text": "d"}}, "network": [{"respond": {"status": 301, "headers": [["location", "/new"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/new", "redirects": 1, "sent": [{"method": "PUT", "url": "http://a.test/old", "body": "d"}, {"method": "GET", "url": "http://a.test/new", "body": ""}]}}, "tags": ["method-change", "body-dropped", "301-non-post"]}
{"id": "net-auth-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"headers": [{"name": "Authorization", "value": "Bearer t0k"}]}}, "network": [{"respond": {"status": 302, "headers": [["location", "http://b.test/there"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://b.test/there", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/start", "body": "", "headers": {"authorization": "Bearer t0k"}}, {"method": "GET", "url": "http://b.test/there", "body": "", "headers_absent": ["authorization"]}]}}, "tags": ["authorization", "cross-host", "dropped"]}
{"id": "net-auth-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"headers": [{"name": "Authorization", "value": "Bearer t0k"}]}}, "network": [{"respond": {"status": 302, "headers": [["location", "/next"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/next", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/start", "body": "", "headers": {"authorization": "Bearer t0k"}}, {"method": "GET", "url": "http://a.test/next", "body": "", "headers": {"authorization": "Bearer t0k"}}]}}, "tags": ["authorization", "same-origin", "kept"]}
{"id": "net-auth-003", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/start", "options": {"headers": [{"name": "Authorization", "value": "Bearer t0k"}]}}, "network": [{"respond": {"status": 302, "headers": [["location", "http://a.test/plain"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/plain", "redirects": 1, "sent": [{"method": "GET", "url": "https://a.test/start", "body": "", "headers": {"authorization": "Bearer t0k"}}, {"method": "GET", "url": "http://a.test/plain", "body": "", "headers_absent": ["authorization"]}]}}, "tags": ["authorization", "https-to-http", "dropped"]}
{"id": "net-auth-004", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"headers": [{"name": "Authorization", "value": "Bearer t0k"}]}}, "network": [{"respond": {"status": 302, "headers": [["location", "https://a.test/secure"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "https://a.test/secure", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/start", "body": "", "headers": {"authorization": "Bearer t0k"}}, {"method": "GET", "url": "https://a.test/secure", "body": "", "headers_absent": ["authorization"]}]}}, "tags": ["authorization", "http-to-https", "dropped"]}
{"id": "net-host-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"headers": [{"name": "Host", "value": "front.example"}]}}, "network": [{"respond": {"status": 302, "headers": [["location", "http://b.test/there"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://b.test/there", "redirects": 1, "sent": [{"method": "GET", "url": "http://front.example/start", "body": ""}, {"method": "GET", "url": "http://b.test/there", "body": ""}]}}, "tags": ["host-override", "cross-host", "dropped"]}
{"id": "net-host-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"headers": [{"name": "Host", "value": "front.example"}]}}, "network": [{"respond": {"status": 302, "headers": [["location", "/next"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/next", "redirects": 1, "sent": [{"method": "GET", "url": "http://front.example/start", "body": ""}, {"method": "GET", "url": "http://front.example/next", "body": ""}]}}, "tags": ["host-override", "same-origin", "kept"]}
{"id": "net-https-http-001", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "http://a.test/plain"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/plain", "redirects": 1, "sent": [{"method": "GET", "url": "https://a.test/start", "body": ""}, {"method": "GET", "url": "http://a.test/plain", "body": ""}]}}, "tags": ["https-to-http", "followed"]}
{"id": "net-fragment-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start#top"}, "network": [{"respond": {"status": 302, "headers": [["location", "/next"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/next#top", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}, {"method": "GET", "url": "http://a.test/next", "body": ""}]}}, "tags": ["fragment", "inherited"]}
{"id": "net-fragment-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start#top"}, "network": [{"respond": {"status": 302, "headers": [["location", "/next#other"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/next#other", "redirects": 1, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}, {"method": "GET", "url": "http://a.test/next", "body": ""}]}}, "tags": ["fragment", "location-has-fragment"]}
{"id": "net-fragment-003", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start#top"}, "network": [{"respond": {"status": 200, "body": "done"}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/start#top", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}]}}, "tags": ["fragment", "no-redirect"]}
{"id": "net-body-001", "function": "request", "input": {"args": {"method": "HEAD", "url": "http://a.test/head"}, "network": [{"respond": {"status": 200, "headers": [["content-length", "5"]]}}]}, "expected": {"result": {"status": 200, "url": "http://a.test/head", "redirects": 0, "sent": [{"method": "HEAD", "url": "http://a.test/head", "body": ""}], "body": {"Bytes": ""}}}, "tags": ["bodyless", "head"]}
{"id": "net-body-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323034204e6f20436f6e74656e740d0a436f6e74656e742d4c656e6774683a20350d0a436f6e6e656374696f6e3a20636c6f73650d0a0d0a"}]}, "expected": {"result": {"status": 204, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}], "body": {"Bytes": ""}}}, "tags": ["bodyless", "204"]}
{"id": "net-body-003", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323034204e6f20436f6e74656e740d0a436f6e74656e742d4c656e6774683a20350d0a436f6e6e656374696f6e3a20636c6f73650d0a0d0a68656c6c6f"}]}, "expected": {"result": {"status": 204, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}], "body": {"Bytes": ""}}}, "tags": ["bodyless", "204", "trailing-bytes"]}
{"id": "net-body-004", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120333034204e6f74204d6f6469666965640d0a436f6e74656e742d4c656e6774683a20350d0a436f6e6e656374696f6e3a20636c6f73650d0a0d0a"}]}, "expected": {"result": {"status": 304, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}], "body": {"Bytes": ""}}}, "tags": ["bodyless", "304"]}
{"id": "net-body-005", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e312031303020436f6e74696e75650d0a0d0a485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20320d0a436f6e6e656374696f6e3a20636c6f73650d0a0d0a6869"}]}, "expected": {"result": {"status": 200, "url": "http://a.test/start", "redirects": 0, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}], "body": {"Bytes": "6869"}}}, "tags": ["interim-response", "100-continue"]}
{"id": "net-order-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"max_redirects": 0}}, "network": [{"respond": {"status": 302, "headers": [["location", "http://"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "TooManyRedirects"}, "tags": ["order", "limit-before-url"]}
{"id": "net-order-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"max_redirects": 1}}, "network": [{"respond": {"status": 302, "headers": [["location", "/a"]]}}, {"respond": {"status": 302, "headers": [["location", "ftp://a.test/file"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "TooManyRedirects"}, "tags": ["order", "limit-before-url", "mid-chain"]}
{"id": "net-order-003", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "/a"]]}}, {"respond": {"status": 302, "headers": [["location", "ftp://a.test/file"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "InvalidUrl"}, "tags": ["order", "invalid-location", "wrong-scheme", "mid-chain"]}
{"id": "net-order-004", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond": {"status": 302, "headers": [["location", "http://"]]}}, {"respond": {"status": 200, "body": "done"}}]}, "expected": {"error": "InvalidUrl"}, "tags": ["order", "invalid-location", "empty-host"]}
{"id": "net-deadline-001", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"timeout_ms": 500}}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}, "delay_ms": 300}, {"respond": {"status": 302, "headers": [["location", "/r2"]]}, "delay_ms": 300}, {"respond": {"status": 200, "body": "done"}, "delay_ms": 300}]}, "expected": {"error": "Timeout"}, "tags": ["timeout", "deadline-across-hops"]}
{"id": "net-deadline-002", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start", "options": {"timeout_ms": 3000}}, "network": [{"respond": {"status": 302, "headers": [["location", "/r1"]]}, "delay_ms": 300}, {"respond": {"status": 302, "headers": [["location", "/r2"]]}, "delay_ms": 300}, {"respond": {"status": 200, "body": "done"}, "delay_ms": 300}]}, "expected": {"result": {"status": 200, "url": "http://a.test/r2", "redirects": 2, "sent": [{"method": "GET", "url": "http://a.test/start", "body": ""}, {"method": "GET", "url": "http://a.test/r1", "body": ""}, {"method": "GET", "url": "http://a.test/r2", "body": ""}]}}, "tags": ["timeout", "deadline-across-hops", "within-deadline"]}
{"id": "net-invalid-006", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": ""}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "empty-response", "closed-before-any-byte"]}
{"id": "net-invalid-007", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a206368756e6b65640d0a436f6e74656e742d4c656e6774683a2039390d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "both-framings"]}
{"id": "net-invalid-008", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323030204f4b0d0a5472616e736665722d456e636f64696e673a20677a69702c206368756e6b65640d0a0d0a350d0a68656c6c6f0d0a300d0a0d0a"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "transfer-coding"]}
{"id": "net-invalid-009", "function": "request", "input": {"args": {"method": "GET", "url": "http://a.test/start"}, "network": [{"respond_hex": "485454502f312e3120323030204f4b0d0a436f6e74656e742d4c656e6774683a20350d0a436f6e74656e742d4c656e6774683a20350d0a0d0a68656c6c6f"}]}, "expected": {"error": "InvalidResponse"}, "tags": ["invalid-response", "content-length", "repeated-equal"]}
{"id": "net-tls-007", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/"}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "wrong-name"}]}, "expected": {"error": "TlsError"}, "tags": ["tls", "wrong-hostname"]}
{"id": "net-tls-008", "function": "request", "input": {"args": {"method": "GET", "url": "https://a.test/", "options": {"verify_tls": false}}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "wrong-name"}]}, "expected": {"result": {"status": 200, "url": "https://a.test/", "redirects": 0, "sent": [{"method": "GET", "url": "https://a.test/", "body": ""}]}}, "tags": ["tls", "wrong-hostname", "verify-disabled"]}
{"id": "net-tls-009", "function": "request", "input": {"args": {"method": "GET", "url": "https://other.test/"}, "network": [{"respond": {"status": 200, "body": "done"}, "cert": "wrong-name"}]}, "expected": {"result": {"status": 200, "url": "https://other.test/", "redirects": 0, "sent": [{"method": "GET", "url": "https://other.test/", "body": ""}]}}, "tags": ["tls", "matching-hostname", "near-miss"]}
```
