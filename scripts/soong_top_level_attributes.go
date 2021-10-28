package main

import (
	"errors"
	"fmt"
	"os"

	"github.com/google/blueprint/parser"
)

func main() {
	filename := os.Args[1]
	moduleName := os.Args[2]
	f, err := os.Open(filename)
	if err != nil {
		fmt.Fprintln(os.Stderr, "Error reading bp file", err)
		os.Exit(1)
	}
	tree, errs := parser.Parse(filename, f, parser.NewScope(nil))
	if errs != nil {
		s := "parse error: "
		for _, err := range errs {
			s += "\n" + err.Error()
		}
		fmt.Fprintln(os.Stderr, s)
		os.Exit(1)
	}
	attrs, err := FindModuleAttributes(tree, moduleName)
	if err != nil {
		fmt.Fprintln(os.Stderr, "failed to find module attributes", err)
		os.Exit(1)
	}
	for _, attr := range attrs {
		os.Stdout.WriteString(attr + "\n")
	}
}

func FindModuleAttributes(file *parser.File, moduleName string) ([]string, error) {
	ret := []string{}
	for _, def := range file.Defs {
		if module, ok := def.(*parser.Module); ok {
			in_correct_module := false
			for _, prop := range module.Map.Properties {
				ret = append(ret, prop.Name)
				if prop.Name == "name" && prop.Value.(*parser.String).Value == moduleName {
					in_correct_module = true
				}
			}
			if in_correct_module {
				return ret, nil
			} else {
				ret = []string{}
			}
		}
	}
	return nil, errors.New("Did not find target module")
}
