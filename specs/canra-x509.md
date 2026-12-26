---
feature: canra-x509
status: stable
keywords: [x509, X509, Certificate, X509Error, X509VerifyError, parse, verify, rfc5280, path-validation, canra, SavedSpec, test vectors]
category: crypto
---

# X.509 held to the saved spec `canra/x509`

## Documentation

`X509` (`stdlib/crypto/x509/X509.maxon`) answers the vectors of the saved spec `canra/x509`, and `SpecText` is that
spec's text.

| Function of the spec | Call | Answer |
|---|---|---|
| `parse` | `X509.parse(der)` | every field of the spec's `Certificate`, each read from the `Certificate`, or the name of the `X509Error` |
| `verify` | `X509.verify(leaf, intermediates: ders, roots: ders, host: h, now: seconds, purpose: p)` | the chain, or the name of the `X509VerifyError` |

The case disputes the vectors in which the spec refuses a certificate for an algorithm that the library does not
verify, SHA-1 with RSA among them. `X509.parse` reads such a certificate, with `X509SignatureAlgorithm.unknown` or
`sha1WithRsaEncryption`, or `X509KeyAlgorithm.unknown`, and the algorithm is refused where a signature is checked:
systems trust roots that are signed by themselves with SHA-1, a signature that nothing checks.

The spec's `blob` lines are data: a text `@name` is the hexadecimal text of a whole blob, its parts joined in increasing
order, and `@name[start:end]` that of its bytes from `start` up to `end`.

The case leaves out, class by class, a purpose that `X509Purpose` does not name, and the post-quantum part of the spec,
ML-DSA and ML-KEM with their `InvalidKeyUsage`, which the library lacks, by the tags that name its algorithms. A class of
ML-DSA or ML-KEM is left out whole, also where a vector's answer does not turn on the algorithm.

## Tests

<!-- test: canra-x509.vectors -->
<!-- vectors: canra/x509 parts=2 -->
<!-- covers: stdlib/crypto/x509, stdlib/crypto/x509error -->
```maxon
typealias BlobTexts = Map with (String, String)

// One part of a blob, as a line of the spec states it.
type BlobPart
	let name as String
	let part as SpecInteger
	let digits as String

	static function of(line SpecVector) returns Self throws SpecProblem
		let name = try line.given.textAt("name")
		let part = try line.given.integerAt("part")
		let digits = try line.given.textAt("data_hex")
		return Self{name: name, part: part, digits: digits}
	end 'of'
end 'BlobPart'

typealias BlobParts = Array with BlobPart

type X509Answers implements SpecAnswers
	static function create() returns Self
		return Self{}
	end 'create'

	function answer(mutates self, vector SpecVector) returns SpecAnswer throws SpecProblem
		match vector.operation 'called'
			"parse" then return try parsed(vector.given)
			"verify" then return try verified(vector.given)
			default throws SpecProblem.unanswered(vector.operation.clone())
		end 'called'
	end 'answer'
end 'X509Answers'

function parsed(given SpecValue) returns SpecAnswer throws SpecProblem
	let der = try given.bytesAt("der")
	let certificate = try X509.parse(der) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(certificateRecord(certificate))
end 'parsed'

function certificateRecord(certificate Certificate) returns SpecValue
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("version", value: SpecValue.number("{certificate.version}")))
	fields.push(SpecField.create("serial", value: SpecValue.bytes(certificate.serialNumber.clone())))
	fields.push(SpecField.create("signature_algorithm", value: SpecValue.text(signatureAlgorithmName(certificate.signatureAlgorithm))))
	fields.push(SpecField.create("issuer", value: nameRecord(certificate.issuer)))
	fields.push(SpecField.create("subject", value: nameRecord(certificate.subject())))
	fields.push(SpecField.create("not_before", value: SpecValue.number("{certificate.notBefore}")))
	fields.push(SpecField.create("not_after", value: SpecValue.number("{certificate.notAfter}")))
	fields.push(SpecField.create("public_key", value: publicKeyRecord(certificate.publicKey())))
	fields.push(SpecField.create("basic_constraints", value: basicConstraintsValue(certificate)))
	fields.push(SpecField.create("key_usage", value: keyUsageValue(certificate)))
	fields.push(SpecField.create("ext_key_usage", value: extendedKeyUsageValue(certificate)))
	fields.push(SpecField.create("subject_alt_name", value: subjectAltNameValue(certificate)))
	fields.push(SpecField.create("authority_key_id", value: authorityKeyIdValue(certificate)))
	fields.push(SpecField.create("subject_key_id", value: subjectKeyIdValue(certificate)))
	fields.push(SpecField.create("name_constraints", value: nameConstraintsValue(certificate)))
	fields.push(SpecField.create("tbs_certificate", value: SpecValue.bytes(certificate.tbsCertificate.clone())))
	fields.push(SpecField.create("signature", value: SpecValue.bytes(certificate.signature.clone())))
	return SpecValue.record(fields)
end 'certificateRecord'

function signatureAlgorithmName(algorithm X509SignatureAlgorithm) returns String
	return match algorithm 'name'
		ecdsaWithSha256 gives "ecdsa-with-sha256"
		ecdsaWithSha384 gives "ecdsa-with-sha384"
		sha256WithRsaEncryption gives "sha256-with-rsa-encryption"
		sha384WithRsaEncryption gives "sha384-with-rsa-encryption"
		sha512WithRsaEncryption gives "sha512-with-rsa-encryption"
		rsassaPssSha256 gives "rsassa-pss-sha256"
		rsassaPssSha384 gives "rsassa-pss-sha384"
		rsassaPssSha512 gives "rsassa-pss-sha512"
		ed25519 gives "ed25519"
		sha1WithRsaEncryption gives "sha1-with-rsa-encryption"
		unknown gives "unknown"
	end 'name'
end 'signatureAlgorithmName'

function nameRecord(name X509Name) returns SpecValue
	var attributes = SpecValues.create(0)
	for attribute in name.attributes 'eachAttribute'
		var fields = SpecFields.create(0)
		fields.push(SpecField.create("oid", value: SpecValue.text(attribute.oid.clone())))
		fields.push(SpecField.create("name", value: shortNameValue(attribute)))
		fields.push(SpecField.create("value", value: SpecValue.text(attribute.value.clone())))
		attributes.push(SpecValue.record(fields))
	end 'eachAttribute'
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("der", value: SpecValue.bytes(name.der())))
	fields.push(SpecField.create("attributes", value: SpecValue.list(attributes)))
	return SpecValue.record(fields)
end 'nameRecord'

function shortNameValue(attribute X509Attribute) returns SpecValue
	let name = try attribute.shortName() otherwise return SpecValue.absent
	return SpecValue.text(name)
end 'shortNameValue'

function publicKeyRecord(key X509PublicKey) returns SpecValue
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("algorithm", value: SpecValue.text(keyAlgorithmName(key.algorithm))))
	fields.push(SpecField.create("der", value: SpecValue.bytes(key.der())))
	return SpecValue.record(fields)
end 'publicKeyRecord'

function keyAlgorithmName(algorithm X509KeyAlgorithm) returns String
	return match algorithm 'name'
		rsa gives "rsa"
		ecP256 gives "ec-p256"
		ecP384 gives "ec-p384"
		ed25519 gives "ed25519"
		unknown gives "unknown"
	end 'name'
end 'keyAlgorithmName'

function basicConstraintsValue(certificate Certificate) returns SpecValue
	let constraints = try certificate.basicConstraints() otherwise return SpecValue.absent
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("ca", value: SpecValue.flag(constraints.isCertificateAuthority)))
	fields.push(SpecField.create("path_len", value: pathLengthValue(constraints)))
	return SpecValue.record(fields)
end 'basicConstraintsValue'

function pathLengthValue(constraints X509BasicConstraints) returns SpecValue
	let limit = try constraints.pathLength() otherwise return SpecValue.absent
	return SpecValue.number("{limit}")
end 'pathLengthValue'

function keyUsageValue(certificate Certificate) returns SpecValue
	let usages = try certificate.keyUsage() otherwise return SpecValue.absent
	var names = SpecValues.create(0)
	for usage in usages 'eachUsage'
		names.push(SpecValue.text(keyUsageName(usage)))
	end 'eachUsage'
	return SpecValue.list(names)
end 'keyUsageValue'

function keyUsageName(usage X509KeyUsage) returns String
	return match usage 'name'
		digitalSignature gives "digital-signature"
		contentCommitment gives "content-commitment"
		keyEncipherment gives "key-encipherment"
		dataEncipherment gives "data-encipherment"
		keyAgreement gives "key-agreement"
		keyCertSign gives "key-cert-sign"
		crlSign gives "crl-sign"
		encipherOnly gives "encipher-only"
		decipherOnly gives "decipher-only"
	end 'name'
end 'keyUsageName'

function extendedKeyUsageValue(certificate Certificate) returns SpecValue
	let purposes = try certificate.extendedKeyUsage() otherwise return SpecValue.absent
	return textList(purposes)
end 'extendedKeyUsageValue'

function subjectAltNameValue(certificate Certificate) returns SpecValue
	let names = try certificate.subjectAltName() otherwise return SpecValue.absent
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("dns_names", value: textList(names.dnsNames())))
	fields.push(SpecField.create("ip_addresses", value: bytesList(names.ipAddresses())))
	return SpecValue.record(fields)
end 'subjectAltNameValue'

function authorityKeyIdValue(certificate Certificate) returns SpecValue
	let identifier = try certificate.authorityKeyId() otherwise return SpecValue.absent
	return SpecValue.bytes(identifier)
end 'authorityKeyIdValue'

function subjectKeyIdValue(certificate Certificate) returns SpecValue
	let identifier = try certificate.subjectKeyId() otherwise return SpecValue.absent
	return SpecValue.bytes(identifier)
end 'subjectKeyIdValue'

function nameConstraintsValue(certificate Certificate) returns SpecValue
	let constraints = try certificate.nameConstraints() otherwise return SpecValue.absent
	var fields = SpecFields.create(0)
	fields.push(SpecField.create("permitted_dns_names", value: textList(constraints.permittedDnsNames())))
	fields.push(SpecField.create("excluded_dns_names", value: textList(constraints.excludedDnsNames())))
	fields.push(SpecField.create("permitted_ip_ranges", value: bytesList(constraints.permittedIpRanges())))
	fields.push(SpecField.create("excluded_ip_ranges", value: bytesList(constraints.excludedIpRanges())))
	return SpecValue.record(fields)
end 'nameConstraintsValue'

function textList(texts StringArray) returns SpecValue
	var items = SpecValues.create(0)
	for text in texts 'eachText'
		items.push(SpecValue.text(text.clone()))
	end 'eachText'
	return SpecValue.list(items)
end 'textList'

function bytesList(values ByteArrays) returns SpecValue
	var items = SpecValues.create(0)
	for value in values 'eachValue'
		items.push(SpecValue.bytes(value.clone()))
	end 'eachValue'
	return SpecValue.list(items)
end 'bytesList'

function verified(given SpecValue) returns SpecAnswer throws SpecProblem
	let leaf = try given.bytesAt("leaf_der")
	let intermediates = try certificatesAt(given, name: "intermediates_der_hex")
	let roots = try certificatesAt(given, name: "roots_der_hex")
	let host = try hostOf(given)
	let now = (try given.integerAt("now_unix")) as UnixSeconds
	let purpose = try purposeOf(given)
	let chain = try X509.verify(leaf, intermediates: intermediates, roots: roots, host: host, now: now, purpose: purpose) otherwise (refusal) 'refused'
		return SpecAnswer.refuses(refusal.name)
	end 'refused'
	return SpecAnswer.gives(bytesList(chain))
end 'verified'

function certificatesAt(given SpecValue, name String) returns ByteArrays throws SpecProblem
	var certificates = ByteArrays.create(0)
	for item in try given.itemsAt(name) 'eachItem'
		match item 'kind'
			text(digits) then certificates.push(try certificateBytes(digits, name: name))
			default throws SpecProblem.argument(name.clone(), problem: "holds an item that is no text")
		end 'kind'
	end 'eachItem'
	return certificates
end 'certificatesAt'

function certificateBytes(digits String, name String) returns ByteArray throws SpecProblem
	return try Hex.decode(digits) otherwise throw SpecProblem.argument(name.clone(), problem: "holds an item that is no hexadecimal text")
end 'certificateBytes'

function hostOf(given SpecValue) returns X509VerifyHost throws SpecProblem
	match try given.at("host") 'host'
		absent then return X509VerifyHost.none
		text(name) then return X509VerifyHost.named(name.clone())
		default throws SpecProblem.argument("host", problem: "is neither a name nor null")
	end 'host'
end 'hostOf'

function purposeOf(given SpecValue) returns X509Purpose throws SpecProblem
	if not given.has("purpose") then return X509Purpose.serverAuth
	match try given.textAt("purpose") 'purpose'
		"serverAuth" then return X509Purpose.serverAuth
		"clientAuth" then return X509Purpose.clientAuth
		default throws SpecProblem.argument("purpose", problem: "names no purpose of X509Purpose")
	end 'purpose'
end 'purposeOf'

// Each blob of the spec by its name: its parts, joined in increasing order.
function blobTexts(lines SpecVectors) returns BlobTexts throws SpecProblem
	var parts = BlobParts.create(0)
	for line in lines 'eachLine'
		parts.push(try BlobPart.of(line))
	end 'eachLine'
	parts.sortBy(function(left BlobPart, right BlobPart) gives left.part.compare(right.part))
	var blobs = BlobTexts.create()
	for part in parts 'eachPart'
		let before = try blobs.get(part.name) otherwise ""
		blobs.upsert(part.name.clone(), value: "{before}{part.digits}")
	end 'eachPart'
	return blobs
end 'blobTexts'

function resolved(text String, blobs BlobTexts) returns String
	if not text.startsWith("@") then return text.clone()
	let pieces = text.split("[")
	let name = (try pieces.get(0) otherwise panic("a split has a part")).replace("@", with: "")
	let whole = try blobs.get(name) otherwise panic("a reference names no blob of the spec")
	if pieces.count() == 1 then return whole.clone()
	let bounds = (try pieces.get(1) otherwise panic("a split of two has a second part")).replace("]", with: "").split(":")
	let first = digitsBefore(try bounds.get(0) otherwise panic("a range has a start"))
	let past = digitsBefore(try bounds.get(1) otherwise panic("a range has an end"))
	return whole.sliceBytes(first, endPos: past).clone()
end 'resolved'

// Two hexadecimal digits spell each byte before the offset.
function digitsBefore(offset String) returns Count
	let bytes = try Count.fromString(offset) otherwise panic("an offset is written in digits")
	return try bytes * 2 otherwise panic("an offset is within its blob")
end 'digitsBefore'

function checkX509() throws TestFailure
	var spec = try SavedSpec.of(SpecText, name: "canra/x509")
	let blobs = try blobTexts(spec.dataOf("blob")) otherwise panic("a blob line has a name, a part and data")
	spec.rewriteTexts(function(text String) gives resolved(text, blobs: blobs))
	spec.leaveOut(SpecSet.argument("purpose", value: "codeSigning"), reason: "X509Purpose names no other purpose, so the call does not compile")
	for algorithm in ["ml-dsa", "ml-dsa-44", "ml-dsa-65", "ml-dsa-87", "ml-kem-512", "ml-kem-768", "ml-kem-1024"] 'eachPostQuantumTag'
		spec.leaveOut(SpecSet.tag(algorithm.clone()), reason: "the library has no ML-DSA or ML-KEM")
	end 'eachPostQuantumTag'
	spec.leaveOut(SpecSet.tag("key-length"), reason: "the library has no ML-DSA or ML-KEM, so it checks no length of such a key")
	let unverified = [
		"parse-err-001", "parse-err-014", "parse-err-015", "parse-err-034", "parse-err-086", "parse-err-087",
		"parse-err-088", "parse-err-089", "parse-err-090", "parse-err-134", "parse-err-136", "parse-err-217",
		"parse-err-218", "parse-err-638", "parse-err-639", "parse-err-640", "parse-err-641", "parse-err-642",
		"parse-err-643", "parse-err-644", "parse-err-645", "parse-err-646", "parse-err-647", "parse-err-648",
		"parse-err-649", "parse-err-650", "parse-err-651", "parse-err-652", "parse-err-653", "parse-err-654",
		"parse-err-655", "parse-err-656", "parse-err-657", "parse-err-658", "parse-err-659", "parse-err-660",
		"parse-err-661", "parse-err-662", "parse-err-663", "parse-err-664", "parse-err-665", "parse-err-666",
		"parse-err-667"
	]
	spec.dispute(unverified, reason: "X509.parse reads a certificate of an algorithm that the library does not verify: systems trust roots signed by themselves with SHA-1")
	spec.dispute(["parse-err-057", "parse-err-579", "parse-err-585"], reason: "X509.parse reads on past such an algorithm, so a later fault decides the error")
	spec.dispute(["verify-err-011"], reason: "X509.verify refuses an algorithm where it checks a signature, and with no issuer it checks none")
	try spec.check(X509Answers.create())
end 'checkX509'

function main() returns ExitCode
	try checkX509() otherwise return 1
	return 0
end 'main'
```
```exitcode
0
```
