package main

import (
	"android/bazel/mkcompare"
	"bufio"
	"flag"
	"fmt"
	"math"
	"os"
	"regexp"
	"runtime"
	"runtime/pprof"
	"sort"
	"strings"
)

var cpuprofile = flag.String("cpuprofile", "", "write cpu profile to `file`")
var memprofile = flag.String("memprofile", "", "write memory profile to `file`")
var ignoredVariables = flag.String("ignore_variables", "", "comma-separated list of variables to ignore")
var maxDiff = flag.Int("m", math.MaxInt, "stop after finding N different modules")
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

// classify takes two maps with string keys and retur
func classify[K comparable, V interface{}](mLeft map[K]V, mRight map[K]V) (left []K, common []K, right []K) {
	for k := range mLeft {
		if _, ok := mRight[k]; ok {
			common = append(common, k)
		} else {
			left = append(left, k)
		}
	}
	for k := range mRight {
		if _, ok := mLeft[k]; !ok {
			right = append(right, k)
		}
	}

	return left, common, right
}

func variablesToDictionary(vars []mkcompare.MkVariable, ignore map[string]bool) map[string]string {
	dict := make(map[string]string)
	if ignore == nil {
		for _, v := range vars {
			dict[v.Name] = v.Value
		}
	} else {
		for _, v := range vars {
			if _, ok := ignore[v.Name]; !ok {
				dict[v.Name] = v.Value
			}
		}
	}
	return dict
}

var normalizer = map[string]func(ref, our string) (string, string){
	"LOCAL_SOONG_INSTALL_PAIRS":         normalizeInstallPairs,
	"LOCAL_COMPATIBILITY_SUPPORT_FILES": normalizeInstallPairs,
}

var rexRemoveInstallSource = regexp.MustCompile("([^ ]+:)")

func normalizeInstallPairs(ref string, our string) (string, string) {
	return rexRemoveInstallSource.ReplaceAllString(ref, ""), rexRemoveInstallSource.ReplaceAllString(our, "")
}

var missingVariables = make(map[string][]string)
var extraVariables = make(map[string][]string)

// compare compares modules, prints the differences and returns true if they are
// considered same.
func compare(moduleName string, refMod mkcompare.MkModule, ourMod mkcompare.MkModule) bool {
	eq := true
	printPrefix := func() {
		if !eq {
			return
		}
		fmt.Printf("\n%s:\n", moduleName)
		eq = false
	}

	if refMod.Type != ourMod.Type {
		printPrefix()
		fmt.Printf("  type %s <-> %s\n", refMod.Type, ourMod.Type)
	}

	if refMod.Extras != ourMod.Extras {
		printPrefix()
		fmt.Printf("  extras %d <-> %d\n", refMod.Extras, ourMod.Extras)
	}

	refVars := variablesToDictionary(refMod.Variables, ignoredVarSet)
	ourVars := variablesToDictionary(ourMod.Variables, ignoredVarSet)
	missing, common, extra := classify(refVars, ourVars)

	addToErrorList := func(d map[string][]string, items []string) {
		if len(items) == 0 {
			return
		}
		for _, v := range items {
			d[v] = append(d[v], moduleName)
		}
		eq = false
	}
	addToErrorList(missingVariables, missing)
	addToErrorList(extraVariables, extra)

	if len(common) > 0 {
		for _, v := range common {
			doSort := true // TODO(asmundak): find if for some variables the value shold not be sorted
			refValue := refVars[v]
			ourValue := ourVars[v]
			if f, ok := normalizer[v]; ok {
				refValue, ourValue = f(refValue, ourValue)
			}
			missingItems, extraItems := compareVariableValues(refValue, ourValue, doSort)
			if len(missingItems) == 0 || len(extraItems) == 0 {
				continue
			}
			printPrefix()
			fmt.Printf("   %s value:\n", v)
			if len(missingItems) > 0 {
				fmt.Printf("    -%v\n", missingItems)
			}
			if len(extraItems) > 0 {
				fmt.Printf("    +%v\n", extraItems)
			}
		}
	}

	return eq
}

var rexReplace1 = regexp.MustCompile("out/bazel/output/execroot/__main__/bazel-out/([^/]+)/bin")

func compareVariableValues(ref string, our string, sortItems bool) ([]string, []string) {
	refTokens := strings.Split(ref, " ")
	ourTokens := strings.Split(our, " ")
	if sortItems {
		sort.Strings(refTokens)
		sort.Strings(ourTokens)
	}
	var missing []string
	var extra []string
	refStream := &tokenStream{refTokens, 0}
	ourStream := &tokenStream{ourTokens, 0}
	refToken := refStream.next()
	ourToken := ourStream.next()
	compare := 0
	for refToken != tsEOF || ourToken != tsEOF {
		if refToken == tsEOF {
			compare = 1
		} else if ourToken == tsEOF {
			compare = -1
		} else {
			compare = 0
			if refToken <= ourToken {
				compare = -1
			}
			if refToken >= ourToken {
				compare = compare + 1
			}
		}
		switch compare {
		case -1:
			missing = append(missing, refToken)
			refToken = refStream.next()
		case 0:
			refToken = refStream.next()
			ourToken = ourStream.next()
		case 1:
			extra = append(extra, ourToken)
			ourToken = ourStream.next()
		}
	}
	return missing, extra
}

const tsEOF = " "

type tokenStream struct {
	tokens  []string
	current int
}

func (ts *tokenStream) atEof() bool {
	return ts.current >= len(ts.tokens)
}

func (ts *tokenStream) next() string {
	if ts.atEof() {
		return tsEOF
	}
	ret := ts.tokens[ts.current]
	ts.current = ts.current + 1
	return ret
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
	if *memprofile != "" {
		f, err := os.Create(*memprofile)
		maybeQuit(err)
		defer f.Close() // error handling omitted for example
		runtime.GC()    // get up-to-date statistics
		maybeQuit(pprof.WriteHeapProfile(f))
	}

	missing, common, extra := classify(refMkFile.Modules, newMkFile.Modules)

	sort.Strings(missing)
	if len(missing) > 0 {
		fmt.Printf("%d missing modules:\n  %v\n", len(missing), missing)
	}

	sort.Strings(extra)
	sort.Strings(common)
	if len(extra) > 0 {
		fmt.Printf("%d extra modules:\n  %v\n", len(extra), extra)
	}
	eq := len(missing) == 0 && len(extra) == 0

	nDiff := 0
	sort.Strings(common)
	for _, m := range common {
		if rc := compare(m, refMkFile.Modules[m], newMkFile.Modules[m]); rc {
			continue
		}
		eq = false
		nDiff = nDiff + 1
		if nDiff >= *maxDiff {
			fmt.Printf("\nOnly the first %d module diffs are shown\n", *maxDiff)
			break
		}
	}

	printVars := func(title string, d map[string][]string) {
		if len(d) > 0 {
			fmt.Println(title)
			for k, v := range d {
				fmt.Printf("  %s in: \n    %v\n", k, v)
			}
		}
	}
	printVars("\nMissing variables:", missingVariables)
	printVars("\nExtra variables:", extraVariables)

	if !eq {
		os.Exit(2)
	}
}
