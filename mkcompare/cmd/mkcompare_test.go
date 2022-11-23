package main

import (
	"android/bazel/mkcompare"
	"reflect"
	"testing"
)

func Test_classify(t *testing.T) {
	type args struct {
		mLeft  map[string]int
		mRight map[string]int
	}
	tests := []struct {
		name       string
		args       args
		wantLeft   []string
		wantCommon []string
		wantRight  []string
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			gotLeft, gotCommon, gotRight := classify(tt.args.mLeft, tt.args.mRight)
			if !reflect.DeepEqual(gotLeft, tt.wantLeft) {
				t.Errorf("classify() gotLeft = %v, want %v", gotLeft, tt.wantLeft)
			}
			if !reflect.DeepEqual(gotCommon, tt.wantCommon) {
				t.Errorf("classify() gotCommon = %v, want %v", gotCommon, tt.wantCommon)
			}
			if !reflect.DeepEqual(gotRight, tt.wantRight) {
				t.Errorf("classify() gotRight = %v, want %v", gotRight, tt.wantRight)
			}
		})
	}
}

func Test_compare(t *testing.T) {
	type args struct {
		m      string
		refMod mkcompare.MkModule
		newMod mkcompare.MkModule
	}
	tests := []struct {
		name string
		args args
		want bool
	}{
		// TODO: Add test cases.
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := compare(tt.args.m, tt.args.refMod, tt.args.newMod); got != tt.want {
				t.Errorf("compare() = %v, want %v", got, tt.want)
			}
		})
	}
}

func Test_compareVariableValues(t *testing.T) {
	tests := []struct {
		name string
		ref  string
		our  string
		sort bool
		want string
	}{
		{"Same", "x a b", "a b x", true, ""},
		{"diff1", "a b c", "d a", true, "-b -c +d"},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := compareVariableValues(tt.ref, tt.our, tt.sort); got != tt.want {
				t.Errorf("compareVariableValues() = %v, want %v", got, tt.want)
			}
		})
	}
}
