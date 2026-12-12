//go:build ignore

package main

import (
	"errors"
	"fmt"
	"go/parser"
	"go/token"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"strings"
)

var license = regexp.MustCompile(`(?i)SPDX-License-Identifier:|Copyright\s+(\(c\)|©|\d{4})`)

var directive = regexp.MustCompile(`^//go:(build|generate|embed|noinline|nosplit|noescape|linkname|norace|nocheckptr|uintptrescapes|wasmimport|wasmexport|debug|fix)(\s|$)`)

func main() {
	fset := token.NewFileSet()
	found, hatched := 0, 0
	for _, root := range []string{"features", "internal"} {
		err := filepath.WalkDir(root, func(path string, d fs.DirEntry, err error) error {
			if err != nil {
				return err
			}
			name := d.Name()
			if d.IsDir() {
				if path != root && (name == "testdata" || name == "vendor" || strings.HasPrefix(name, ".")) {
					return filepath.SkipDir
				}
				return nil
			}
			if !strings.HasSuffix(name, ".go") {
				return nil
			}
			f, err := parser.ParseFile(fset, path, nil, parser.ParseComments)
			if err != nil {
				return err
			}
			for _, im := range f.Imports {
				if im.Path.Value == `"unsafe"` {
					fmt.Printf("HATCH: %s:%d: import \"unsafe\"\n", filepath.ToSlash(path), fset.Position(im.Pos()).Line)
					hatched++
				}
			}
			for _, g := range f.Comments {
				detached := fset.Position(f.Package).Line > fset.Position(g.End()).Line+1
				if g.End() < f.Package && detached && license.MatchString(g.Text()) {
					continue
				}
				for _, c := range g.List {
					if directive.MatchString(c.Text) {
						continue
					}
					text, _, _ := strings.Cut(c.Text, "\n")
					if len(text) > 80 {
						text = text[:80]
					}
					fmt.Printf("COMMENT: %s:%d: %s\n", filepath.ToSlash(path), fset.Position(c.Pos()).Line, strings.TrimSpace(text))
					found++
				}
			}
			return nil
		})
		if err != nil && !errors.Is(err, fs.ErrNotExist) {
			fmt.Println("STACK: lint:", err)
			os.Exit(1)
		}
	}
	if found > 0 {
		fmt.Println("Fix: delete it. Only a license header and //go: directives may stay. A name, a type or a test says why; a check enforces a rule; an exception goes in the task file (AGENTS.md Trust).")
	}
	if hatched > 0 {
		fmt.Println("Fix: remove the escape hatch. Model the type so the compiler accepts the code; parse untyped data once at the boundary (AGENTS.md Trust).")
	}
	if found+hatched > 0 {
		os.Exit(1)
	}
}
