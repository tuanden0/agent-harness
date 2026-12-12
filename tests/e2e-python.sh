#!/bin/sh
# Python stack gates on fixtures/python-sample in a temp dir. Kit gates are in tests/e2e.sh.
root=$(cd "$(dirname "$0")/.." && pwd)
stack=python
. "$root/tests/lib.sh"

# leak <file> <python source>: a file inside features/auth
leak() { printf '%b' "$2" > "$r/sample/features/auth/$1"; }
want="BOUNDARY: features/auth imports features/billing"

setup
expect "clean repo" ok "check: ok"

setup; leak leak.py 'from sample.features.billing.billing import total\n\nTOTAL = total\n'
expect "absolute from-import" fail "$want"

setup; leak leak.py 'import sample.features.billing.billing\n\nTOTAL = sample.features.billing.billing.total\n'
expect "plain import" fail "$want"

setup; leak leak.py 'from ..billing.billing import total\n\nTOTAL = total\n'
expect "relative import ..billing" fail "$want"

setup; leak leak.py 'from .. import billing\n\nB = billing\n'
expect "relative import of the sibling package" fail "$want"

setup; leak test_leak.py 'def test_leak():\n    from sample.features.billing.billing import total\n\n    assert total([]) == 0\n'
expect "import inside a test function" fail "$want"

setup; leak leak.py 'from typing import TYPE_CHECKING\n\nif TYPE_CHECKING:\n    from sample.features.billing.billing import total  # noqa: F401\n'
expect "import under TYPE_CHECKING" fail "$want"

setup; leak note.py '# was: from sample.features.billing.billing import total\nNOTE = "sample.features.billing"\n'
expect "comment mentioning another feature: no BOUNDARY, only COMMENT" fail "COMMENT: sample/features/auth/note.py:1: # was:"

setup; leak doc.py 'def f():\n    """Return one."""\n    return 1\n'
expect "docstring" fail "COMMENT: sample/features/auth/doc.py:2: 'Return one.'"

setup; leak mid.py 'def f(x):\n    y = x + 1\n    """Why y."""\n    return y\n\n\nLIMIT = 3\n"""Attribute doc."""\n'
expect "bare string statement mid-function" fail "COMMENT: sample/features/auth/mid.py:3: 'Why y.'"
expect "attribute docstring" fail "COMMENT: sample/features/auth/mid.py:8: 'Attribute doc.'"

setup; leak fs.py 'x = 1\nf"why: {x} is cached"\n'
expect "bare f-string statement" fail 'COMMENT: sample/features/auth/fs.py:2: f'"'"'why: {x} is cached'"'"

setup; leak vim.py '# vim: set fileencoding=latin-1 :\nX = 1\n'
expect "vim encoding line" ok "check: ok"

setup; leak lic.py '# Copyright (c) 2026 Example Inc.\n# Licensed under the MIT License.\n\nX = 1\n'
expect "license header block" ok "check: ok"

setup; leak lic.py '# Licensed under the MIT License.\n\nX = 1\n# Copyright 2026 after code.\n'
expect "header without a license marker" fail "COMMENT: sample/features/auth/lic.py:1"
expect "copyright text after code" fail "COMMENT: sample/features/auth/lic.py:4"

setup; leak lic.py '# Copyright 2026 Example Inc.\n\n# Why this module exists.\nX = 1\n'
expect "prose comment after a license header" fail "COMMENT: sample/features/auth/lic.py:3"

setup; leak lic.py '# Copyright 2026 Example Inc.\nX = 1\n'
expect "license comment attached to code" fail "COMMENT: sample/features/auth/lic.py:1"

setup; leak sup.py 'import os  # noqa: F401\n'
expect "noqa silences ruff, the comment check still fails" fail "COMMENT: sample/features/auth/sup.py:1: # noqa: F401"

setup; leak ok.py '#!/usr/bin/env python3\n# -*- coding: latin-1 -*-\nURL = "http://x/#frag"\nS = """# not a comment"""\n'
expect "shebang, encoding line and comment-like strings" ok "check: ok"

setup; printf '# Sample package.\n' > "$r/sample/__init__.py"
expect "comment outside features/ and internal/" ok "check: ok"

setup; leak ugly.py 'X   =  1\n'
expect "unformatted file" fail "FORMAT:"

setup; leak lint.py 'import os\n'
expect "lint error" fail "F401"

setup; mkdir -p "$r/sample/features/billing/testdata" && printf 'from sample.features.auth.auth import valid\n\nV = valid\n' > "$r/sample/features/billing/testdata/case.py"
expect "testdata is not a feature module" ok "check: ok"

setup; leak hf.py 'from datasets.features import Features\n\nF = Features\n'
expect "third-party module with a features segment" ok "check: ok"

setup; printf 'REGISTRY = {}\n' > "$r/sample/features/__init__.py"; leak reg.py 'from .. import REGISTRY\n\nR = REGISTRY\n'
expect "name defined in features/__init__.py" ok "check: ok"

setup; printf 'from sample.features.billing.billing import total\n\nTOTAL = total\n' > "$r/sample/features/report.py"
expect "single-module feature imports a feature" fail "BOUNDARY: features/report imports features/billing"

setup; leak auth.pyi 'from sample.features.billing.billing import total\n\nTOTAL = total\n'
expect "stub file imports a feature" fail "$want"

setup; rm "$r"/sample/features/*/test_*.py
expect "repo with no tests yet" ok "check: ok"

setup
expect_missing "STACK: python not found" python3 python py

finish
