import ast
import io
import os
import re
import sys
import tokenize

from boundary import source_files

CODING = re.compile(
    r"^#\s*(-\*-\s*)?(file)?coding[:=]\s*[-\w.]+\s*(-\*-)?\s*$"
    r"|^#\s*vim:\s*set\s+fileencoding=[-\w.]+\s*:\s*$"
)


LICENSE = re.compile(
    r"SPDX-License-Identifier:|Copyright\s+(\(c\)|©|\d{4})", re.IGNORECASE
)
HEADER_TOKENS = {tokenize.COMMENT, tokenize.NL, tokenize.NEWLINE, tokenize.ENCODING}


def in_scope(path):
    parts = path.split(os.sep)[:-1]
    return "features" in parts or "internal" in parts


def comments(source):
    header, rest, in_header = [], [], True
    for tok in tokenize.tokenize(io.BytesIO(source).readline):
        if tok.type not in HEADER_TOKENS:
            in_header = False
        if tok.type != tokenize.COMMENT:
            continue
        line = tok.start[0]
        if line == 1 and tok.string.startswith("#!"):
            continue
        if line <= 2 and CODING.match(tok.string):
            continue
        (header if in_header else rest).append((line, tok.string))
    lines = source.splitlines()
    groups = []
    for line, text in header:
        if groups and groups[-1][-1][0] == line - 1:
            groups[-1].append((line, text))
        else:
            groups.append([(line, text)])
    kept = []
    for group in groups:
        last = group[-1][0]
        detached = last < len(lines) and not lines[last].strip()
        if not (detached and any(LICENSE.search(text) for _, text in group)):
            kept += group
    return kept + rest


def string_statements(tree):
    for node in ast.walk(tree):
        if not isinstance(node, ast.Expr):
            continue
        value = node.value
        if isinstance(value, ast.JoinedStr) or (
            isinstance(value, ast.Constant) and isinstance(value.value, (str, bytes))
        ):
            yield node.lineno, ast.unparse(value).split("\n")[0]


def main():
    found, broken = [], []
    for path in source_files():
        if not in_scope(path):
            continue
        shown = path.replace(os.sep, "/")
        with open(path, "rb") as f:
            source = f.read()
        try:
            items = list(comments(source)) + list(string_statements(ast.parse(source)))
        except (SyntaxError, tokenize.TokenError) as e:
            broken.append(f"SYNTAX: {shown}: {e}")
            continue
        for line, text in sorted(items):
            found.append(f"COMMENT: {shown}:{line}: {text.strip()[:80]}")
    for line in broken + found:
        print(line)
    if found:
        print(
            "Fix: delete it. Only a license header, a shebang and an encoding line may stay."
            " A name, a type or a test says why; a check enforces a rule; an exception goes in the task file (AGENTS.md Trust)."
        )
    return 1 if found or broken else 0


if __name__ == "__main__":
    sys.exit(main())
