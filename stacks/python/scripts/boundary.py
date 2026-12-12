"""Feature boundary check (AGENTS.md "Structure" 2).

Code in features/<a> (a folder or a single module) never imports features/<b>.
Every .py / .pyi file is parsed with ast, so imports in tests, inside functions or under
`if TYPE_CHECKING:` count too. An import counts only when it resolves to a local
features/ folder and names one of its children, so `datasets.features` (third party)
or a name defined in features/__init__.py is not a feature.
"""

import ast
import os
import sys

SKIP_DIRS = {"__pycache__", "node_modules", "site-packages", "venv", "testdata"}


def source_files():
    for dirpath, dirnames, filenames in os.walk("."):
        dirnames[:] = [
            d for d in dirnames if not d.startswith(".") and d not in SKIP_DIRS
        ]
        for name in filenames:
            if name.endswith((".py", ".pyi")):
                yield os.path.normpath(os.path.join(dirpath, name))


def feature_dirs(paths):
    """Each local features/ folder as path segments -> names of its features."""
    dirs = {}
    for path in paths:
        parts = path.split(os.sep)
        if "features" not in parts[:-1]:
            continue
        i = parts.index("features")
        child = parts[i + 1]
        if i + 2 == len(parts):  # a module directly in features/: features/auth.py
            child = child.rsplit(".", 1)[0]
        if child != "__init__":
            dirs.setdefault(tuple(parts[: i + 1]), set()).add(child)
    return dirs


def feature_of(mod, dirs):
    """Feature a module path names, when its prefix up to "features" is a local folder."""
    if "features" not in mod:
        return None
    i = mod.index("features")
    if i + 1 == len(mod):
        return None
    prefix = tuple(mod[: i + 1])
    for d, children in dirs.items():
        if d[-len(prefix) :] == prefix and mod[i + 1] in children:
            return mod[i + 1]
    return None


def imported_modules(tree, pkg_parts):
    """Each module path a file may import, as a list of segments.

    from ..billing import x   in features/auth/m.py  ->  [.., features, billing] and [.., features, billing, x]
    from .. import billing    in features/auth/m.py  ->  [.., features] and [.., features, billing]
    """
    for node in ast.walk(tree):
        if isinstance(node, ast.Import):
            for alias in node.names:
                yield alias.name.split(".")
        elif isinstance(node, ast.ImportFrom):
            base = pkg_parts[: len(pkg_parts) - node.level + 1] if node.level else []
            mod = base + (node.module.split(".") if node.module else [])
            yield mod
            for alias in node.names:
                yield mod + [alias.name]


def main():
    paths = list(source_files())
    dirs = feature_dirs(paths)
    found, broken = set(), []
    for path in paths:
        parts = path.split(os.sep)
        a = feature_of(parts[:-1] + [parts[-1].rsplit(".", 1)[0]], dirs)
        if a is None:
            continue
        try:
            with open(path, "rb") as f:  # bytes: ast honours a BOM or an encoding line
                tree = ast.parse(f.read(), filename=path)
        # ruff skips .gitignore'd files, so an unparsable file can still reach here.
        except SyntaxError as e:
            broken.append(f"SYNTAX: {path}:{e.lineno}: {e.msg}")
            continue
        for mod in imported_modules(tree, parts[:-1]):
            b = feature_of(mod, dirs)
            if b and b != a:
                found.add(f"BOUNDARY: features/{a} imports features/{b} (in {path})")
    for line in broken + sorted(found):
        print(line)
    if found:
        print(
            "Fix: move the shared code to internal/, or pass it in from the caller."
            " A feature never imports another feature."
        )
    return 1 if found or broken else 0


if __name__ == "__main__":
    sys.exit(main())
