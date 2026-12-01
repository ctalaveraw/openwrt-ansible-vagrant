#!/bin/sh
set -eu
umask 077

archive=$1
pubkey=$2
guest_key=/etc/dropbear/authorized_keys

base_hash=$(sha256sum < "$archive")
key_hash=$(sha256sum < "$pubkey")
key_hash=${key_hash%% *}
build_dir=$(dirname "$archive")/prepared-v1/${base_hash%% *}
output=$build_dir/$key_hash.img
mkdir -p "$build_dir"

exec 9>"$build_dir/build.lock"
flock 9

verify_key() {
    actual=$(guestfish --ro --format=raw -a "$1" -m /dev/sda2 checksum sha256 "$guest_key") || return 1
    if [ "$actual" != "$key_hash" ]; then
        echo "Guest authorized_keys checksum mismatch in $1" >&2
        return 1
    fi
}

if [ -f "$output" ]; then
    verify_key "$output"
    printf 'Reused %s\n' "$output"
    exit 0
fi

disk=$(mktemp "$build_dir/.building.XXXXXX")
trap 'rm -f -- "$disk"' 0
trap 'exit 1' HUP INT TERM

gzip -dc "$archive" > "$disk"
guestfish --rw --format=raw -a "$disk" -m /dev/sda2 \
    mkdir-p /etc/dropbear : chmod 0700 /etc/dropbear : \
    upload "$pubkey" "$guest_key" : chown 0 0 "$guest_key" : chmod 0600 "$guest_key"

verify_key "$disk"
chmod 0400 "$disk"
mv "$disk" "$output"
printf 'Built %s\n' "$output"
