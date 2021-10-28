// Copyright (C) 2021 The Android Open Source Project
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//   http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//
// Script that lists all top level attributes of a given module in a given
// .bp file.
//
// Usage: $m bp_top_level_attributes
//        $bp_top_level_attributes packages/apps/Music/Android.bp Music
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
