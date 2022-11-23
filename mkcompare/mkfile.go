package mkcompare

import (
	"bufio"
	"fmt"
	"io"
	"regexp"
)

type MkVariable struct {
	Name  string
	Value string
}

type MkModule struct {
	Type      string
	Extras    int
	Variables []MkVariable
}

type MkFile struct {
	Modules map[string]MkModule
}

type myScanner struct {
	*bufio.Scanner
	lineNo int
}

func (s *myScanner) Scan() bool {
	if s.Scanner.Scan() {
		s.lineNo = s.lineNo + 1
		return true
	}
	return false
}

const moduleBegin = "include $(CLEAR_VARS)"

var (
	rexEmpty   = regexp.MustCompile("^ *$")
	rexAssign  = regexp.MustCompile("^(.*) [:+]= *(.*)$")
	rexInclude = regexp.MustCompile("^-?include *(.*)$")
	rexIgnore1 = regexp.MustCompile("\\$\\(call dist-for-goals")
	rexIgnore2 = regexp.MustCompile("\\$\\(LOCAL_INSTALLED_MODULE\\)")
)

func (mk *MkFile) handleModule(scanner *myScanner) error {
	mod := MkModule{}
	name := ""
	for scanner.Scan() {
		line := scanner.Text()
		if rexEmpty.MatchString(line) {
			break
		}
		if m := rexAssign.FindStringSubmatchIndex(line); len(m) == 6 {
			if line[m[2]:m[3]] == "LOCAL_MODULE" {
				name = line[m[4]:m[5]]
			} else {
				mod.Variables = append(mod.Variables, MkVariable{Name: line[m[2]:m[3]], Value: line[m[4]:m[5]]})
			}
		} else if m := rexInclude.FindStringSubmatchIndex(line); len(m) == 4 {
			if mod.Type != "" {
				return fmt.Errorf("%d: second include for module", scanner.lineNo)
			}
			mod.Type = line[m[2]:m[3]]
		} else if mod.Type != "" {
			mod.Extras = mod.Extras + 1
			continue
		} else if rexIgnore1.MatchString(line) {
			continue
		} else if rexIgnore2.MatchString(line) {
			continue
		} else {
			return fmt.Errorf("%d: unexpected line:\n%s", scanner.lineNo, line)
		}
	}
	if name == "" {
		return fmt.Errorf("%d: the module above lacks LOCAL_MODULE assignment", scanner.lineNo)
	}
	mk.Modules[name] = mod
	return scanner.Err()
}

func ParseMkFile(source io.Reader) (*MkFile, error) {
	scanner := &myScanner{bufio.NewScanner(source), 0}
	buffer := make([]byte, 1000000000)
	scanner.Scanner.Buffer(buffer, len(buffer))
	mkFile := &MkFile{Modules: make(map[string]MkModule)}

	for scanner.Scan() {
		line := scanner.Text()
		if line != moduleBegin {
			continue
		}
		if err := mkFile.handleModule(scanner); err != nil {
			return mkFile, err
		}
	}
	return mkFile, scanner.Err()

}
