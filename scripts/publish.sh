#!/usr/bin/env bash
#
# Publish the three crates in dependency order, skipping the versions crates.io
# already has.
#
# Why the skip: a release is published by a workflow re-run as often as by a
# first run, and the registry is the only source of truth about what went out.
# Without it, a transient failure between nulid_derive and nulid_macros leaves
# nothing that can be re-run.
#
# The feature selection and both feature sets come from the Makefile, so the
# verify build of `nulid` uses the same canonical mapping `make ci` does.
#
set -euo pipefail

VERSION=$(grep -m1 '^version = ' Cargo.toml | sed -E 's/^version = "([^"]+)".*/\1/')
FEATURES=${UUID_FEATURES:?UUID_FEATURES is set by the Makefile}

# nulid depends on both macro crates, so it goes last; the two macro
# crates are independent of each other.
CRATES="nulid_derive nulid_macros nulid"

on_registry() {
    curl -sf -o /dev/null -H "User-Agent: nulid-publish" \
        "https://crates.io/api/v1/crates/$1/${VERSION}"
}

for crate in $CRATES; do
    if on_registry "${crate}"; then
        echo "${crate}@${VERSION} is already on crates.io, skipping"
        continue
    fi

    echo "Publishing ${crate}@${VERSION}..."
    if [ "${crate}" = "nulid" ]; then
        cargo publish --package "${crate}" --features "${FEATURES}"
    else
        cargo publish --package "${crate}"
    fi
    echo "Waiting for crates.io propagation..."
    sleep 30
done
