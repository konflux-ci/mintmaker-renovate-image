#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
    echo "Error: requires exactly one argument - Python minor version (e.g. '3.13')." >&2
    exit 1
fi
PYTHON_VERSION=$1
SRC="${HERMETO_DIR:-/cachi2/output/deps}/generic/python-${PYTHON_VERSION}.tar.gz"

mkdir "${HOME}/python${PYTHON_VERSION}"
tar xf "${SRC}" -C "${HOME}/python${PYTHON_VERSION}"
mv "${HOME}/python${PYTHON_VERSION}/python/"* "${HOME}/python${PYTHON_VERSION}/"
rm -r "${HOME}/python${PYTHON_VERSION}/python"

