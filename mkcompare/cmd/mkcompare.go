package main

import (
	"android/bazel/mkcompare"
	"bufio"
	"flag"
	"fmt"
	"math"
	"os"
	"runtime"
	"runtime/pprof"
	"sort"
	"strings"
)

var cpuprofile = flag.String("cpuprofile", "", "write cpu profile to `file`")
var memprofile = flag.String("memprofile", "", "write memory profile to `file`")
var ignoredVariables = flag.String("ignore_variables", "", "comma-separated list of variables to ignore")
var maxDiff = flag.Int("m", math.MaxInt, "stop after finding N different modules")
var verbose = flag.Bool("v", false, "print per-module difference")
var ignoredVarSet map[string]bool

func maybeQuit(err error) {
	if err == nil {
		return
	}

	fmt.Fprintln(os.Stderr, err)
	os.Exit(1)
}

func parse(path string) *mkcompare.MkFile {
	f, err := os.Open(path)
	maybeQuit(err)
	mkFile, err := mkcompare.ParseMkFile(bufio.NewReader(f))
	maybeQuit(err)
	f.Close()
	return mkFile
}

func processArgs() {
	flag.Usage = func() {
		fmt.Fprintln(os.Stderr, `usage: mkcompare <options> refMkFile mkFile`)
		flag.PrintDefaults()
		os.Exit(2)
	}
	flag.Parse()
	if len(flag.Args()) != 2 {
		flag.Usage()
	}
}

func goParse(path string) chan *mkcompare.MkFile {
	ch := make(chan *mkcompare.MkFile, 1)
	go func() { ch <- parse(path) }()
	return ch
}

func printVars(title string, modulesByVar map[string][]string, mkFile *mkcompare.MkFile) {
	if len(modulesByVar) > 0 {
		fmt.Println(title)
		for varName, mods := range modulesByVar {
			printModulesByType(fmt.Sprintf("  %s, by type:", varName), mods, mkFile)
		}
	}
}

func printModulesByType(title string, moduleNames []string, mkFile *mkcompare.MkFile) {
	prefix := title
	for i, c := range title {
		if string(c) != " " {
			prefix = title[0:i]
			break
		}
	}
	fmt.Println(title)
	sortedTypes, byType := mkFile.ModulesByType(moduleNames)
	for _, t := range sortedTypes {
		fmt.Printf("%s  %s:\n%s    %v\n", prefix, t, prefix, byType[t])
	}
}

func process(refMkFile, ourMkFile *mkcompare.MkFile) bool {
	missingModules, commonModules, extraModules :=
		mkcompare.Classify(refMkFile.Modules, ourMkFile.Modules, func(_ string) bool { return true })

	sort.Strings(missingModules)
	if len(missingModules) > 0 {
		printModulesByType(fmt.Sprintf("%d missing modules, by type:", len(missingModules)),
			missingModules, refMkFile)
	}

	sort.Strings(extraModules)
	sort.Strings(commonModules)
	if len(extraModules) > 0 {
		printModulesByType(fmt.Sprintf("%d extra modules, by type:", len(extraModules)), extraModules, ourMkFile)
	}
	filesAreEqual := len(missingModules)+len(extraModules) == 0

	nDiff := 0
	sort.Strings(commonModules)
	filterVars := func(name string) bool {
		_, ok := ignoredVarSet[name]
		return !ok
	}
	var missingVariables = make(map[string][]string)
	var extraVariables = make(map[string][]string)
	var diffVariables = make(map[string][]string)
	for _, m := range commonModules {
		d := mkcompare.Compare(refMkFile.Modules[m], ourMkFile.Modules[m], filterVars)
		if d.Empty() {
			continue
		}
		filesAreEqual = false
		nDiff = nDiff + 1
		if nDiff >= *maxDiff {
			fmt.Printf("Only the first %d module diffs are processed\n", *maxDiff)
			break
		}
		addToDiffList := func(d map[string][]string, items []string) {
			if len(items) == 0 {
				return
			}
			for _, v := range items {
				d[v] = append(d[v], m)
			}
		}
		addToDiffList(missingVariables, d.MissingVars)
		addToDiffList(extraVariables, d.ExtraVars)
		for _, dv := range d.DiffVars {
			diffVariables[dv.Name] = append(diffVariables[dv.Name], m)
		}
		if *verbose {
			fmt.Println()
			d.Print(os.Stdout, m)
		}
	}
	printVars("\nMissing variables:", missingVariables, refMkFile)
	printVars("\nExtra variables:", extraVariables, ourMkFile)
	printVars("\nDiff variables:", diffVariables, refMkFile)
	return filesAreEqual
}

func main() {
	processArgs()
	if *cpuprofile != "" {
		f, err := os.Create(*cpuprofile)
		maybeQuit(err)
		defer f.Close() // error handling omitted for example
		maybeQuit(pprof.StartCPUProfile(f))
		defer pprof.StopCPUProfile()
	}
	chRef := goParse(flag.Arg(0))
	chNew := goParse(flag.Arg(1))
	if *ignoredVariables != "" {
		ignoredVarSet = make(map[string]bool)
		for _, v := range strings.Split(*ignoredVariables, ",") {
			ignoredVarSet[v] = true
		}
	}
	refMkFile, newMkFile := <-chRef, <-chNew
	equal := process(refMkFile, newMkFile)
	if *memprofile != "" {
		f, err := os.Create(*memprofile)
		maybeQuit(err)
		defer f.Close() // error handling omitted for example
		runtime.GC()    // get up-to-date statistics
		maybeQuit(pprof.WriteHeapProfile(f))
	}
	if !equal {
		os.Exit(2)
	}
}
