#!/bin/sh
set -eu

cd -P "$(dirname "$0")/.."
python=${PYTHON:-python3}

if [ ! -x .venv/bin/python ] || ! .venv/bin/python -m pip --version >/dev/null 2>&1; then
    if ! "$python" -m venv .venv; then
        echo "Could not create .venv. Check PYTHON and its venv/ensurepip support." >&2
        exit 1
    fi
fi

if ! .venv/bin/python -c 'import sys; sys.exit(not ((3, 12) <= sys.version_info[:2] <= (3, 14)))'; then
    echo "ansible-core 2.21 needs Python 3.12 through 3.14 in .venv." >&2
    exit 1
fi

.venv/bin/python -m pip --disable-pip-version-check install -r requirements.txt
