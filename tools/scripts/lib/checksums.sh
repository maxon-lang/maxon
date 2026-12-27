# WHAT THE CHECKSUM FILE IS CALLED AND HOW A FILE IS HASHED — written ONCE, for every script that checks
# one. POSIX sh for the reason `host-binaries.sh` gives.

ChecksumsAsset="SHA256SUMS"

# sha256_command is the host's program that writes a `<hex> <name>` line for each file it is given: a stock macOS host has
# `shasum` but may lack `sha256sum`.
sha256_command() {
	if command -v sha256sum >/dev/null 2>&1; then
		printf 'sha256sum'
	else
		printf 'shasum -a 256'
	fi
}

sha256_of() (
	sha256_line="$($(sha256_command) "$1")" || exit 1
	printf '%s' "${sha256_line%% *}"
)
