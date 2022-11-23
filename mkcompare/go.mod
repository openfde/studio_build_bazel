module android/bazel/mkcompare

require  github.com/google/go-cmp v0.5.7

replace (
  github.com/google/go-cmp v0.5.7 => ../../../external/go-cmp
)
go 1.19
