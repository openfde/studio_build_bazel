#! /usr/bin/make -f

# Running Make on this file verifies that Soong files can be successfully converted to
# Bazel and run. Usage:
#   make -f bp2build.mk [TARGET]
# All the steps will be executed unless TARGET is supplied.
# A target may be (ARCH can be arm, arm64, x86, x86_64):
#   forarch.ARCH   run (bp2build.ARCH+build.ARCH+test.ARH+mainline.ARCH)
#   bp2build.ARCH  run converter
#   build.ARCH     build with Blaze
#   test.ARCH      test with Blaze
#   mainline.ARCH  run Blaze mainline build
# CAVEAT: run `make -f bp2build.mk forarch.ARCH` once before running individual
# steps. Each target above may assume that the previous step was run.
#   test.host      test host with Blaze
#   progress_report prepare conversion progress report
#
# By default the build's output contains only errors when run on a
# developer's machine (i.e., informational and warning messages are suppressed).
# The host is considered a developer machine if $BUILD_NUMBER is set.
# To get a full output on a developer's machine, run it with VERBOSE=1:
#    make -f bp2build.mk VERBOSE=1 [TARGET]

AOSP_ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../../..)
OUT_DIR := $(abspath $(AOSP_ROOT)/out)

ifndef DIST_DIR
DIST_DIR := $(OUT_DIR)/dist
ifdef BUILD_NUMBER
$(warning DIST_DIR not set. Using $(OUT_DIR)/dist. This should only be used for manual developer testing.)
endif
endif

ifneq (,$(BUILD_NUMBER))
VERBOSE := 1
endif

FLAGS := --config=bp2build --config=ci $(if $(VERBOSE),,--ui_event_filters=-INFO,-WARNING --noshow_progress)
TEST_OUTPUT := $(if $(VERBOSE),,--test_summary=terse)
SOONG_OUTPUT := $(if $(VERBOSE),BP2BUILD_VERBOSE=1,BP2BUILD_VERBOSE= ANDROID_QUIET_BUILD=y)
BUILD_TARGETS := //art/... \
  //bionic/... \
  //bootable/recovery/tools/recovery_l10n/... \
  //build/... //cts/... //development/... \
  //external/... \
  //frameworks/... \
  //libnativehelper/... \
  //packages/... \
  //prebuilts/clang/host/linux-x86:all \
  //prebuilts/build-tools/tests/... \
  //platform_testing/... \
  //system/... \
  //tools/apksig/... \
  //tools/platform-compat/...

# These tools only build for host currently
BUILD_TARGETS += -//external/e2fsprogs/misc:all \
	-//external/e2fsprogs/resize:all \
	-//external/e2fsprogs/debugfs:all \
	-//external/e2fsprogs/e2fsck:all

TEST_TARGETS := //build/bazel/...

target_arches := arm arm64 x86 x86_64

forarch_targets := $(addprefix forarch., $(target_arches))
bp2build_targets := $(addprefix bp2build., $(target_arches))
build_targets := $(addprefix build., $(target_arches))
test_targets := $(addprefix test., $(target_arches))
mainline_targets := $(addprefix mainline., $(target_arches))

.PHONY: all $(forarch_targets) $(bp2build_targets) $(build_targets) $(test_targets) $(mainline_targets) test.host progress_report

# Default: build and test everything.
all: $(forarch_targets) test.host progress_report;

# Implicit rules for not work for the phony targets.
# Use static pattern rules instead.
$(forarch_targets): forarch.%: bp2build.% build.% test.% mainline.%;

$(bp2build_targets): bp2build.%:
	$(AOSP_ROOT)/build/soong/soong_ui.bash --make-mode $(SOONG_OUTPUT) TARGET_PRODUCT=aosp_$* --skip-soong-tests bp2build dist
	rm -f out/ninja_build
	tar --mtime='1970-01-01' -czf $(DIST_DIR)/bp2build_generated_workspace_aosp_$*.tar.gz -C out/soong/bp2build .

$(build_targets): build.%:
	tools/bazel --max_idle_secs=5 --output_base=$(OUT_DIR)/bazel/test_output_bases/aosp_$* build $(FLAGS) --config=android -k -- $(BUILD_TARGETS)

$(test_targets): test.%:
	tools/bazel --max_idle_secs=5 --output_base=$(OUT_DIR)/bazel/test_output_bases/aosp_$* test $(FLAGS) --build_tests_only $(TEST_OUTPUT) --config=android -k -- $(TEST_TARGETS)

$(mainline_targets): mainline.%:
	tools/bazel --max_idle_secs=5 --output_base=$(OUT_DIR)/bazel/test_output_bases/aosp_$* run $(FLAGS) --config=android //build/bazel/ci/dist:mainline_modules -- --dist_dir=${DIST_DIR}/mainline_modules_$*

# TODO(b/216626461): add support for host_ldlibs
HOST_INCOMPATIBLE_TARGETS := -//packages/modules/adb:all -//packages/modules/adb/pairing_connection:all

# We can safely build and test all targets on the host linux config, and rely on
# incompatible target skipping for tests that cannot run on the host.
test.host:
	tools/bazel --max_idle_secs=5 test $(FLAGS) --build_tests_only=false $(TEST_OUTPUT) -k -- $(BUILD_TARGETS) $(TEST_TARGETS) $(HOST_INCOMPATIBLE_TARGETS)

progress_modules := com.android.neuralnetworks com.android.media.swcodec
progress_script := tools/bazel run $(FLAGS) --config=linux_x86_64 //build/bazel/scripts/bp2build-progress:bp2build-progress
progress_output_dir := $(DIST_DIR)/bp2build-progress

# Generate bp2build progress reports and graphs for these modules into the dist
# dir so that they can be downloaded from the CI artifact list.
progress_targets := $(addprefix report., $(progress_modules))
.PHONY: $(progress_targets)

progress_report: $(progress_targets)
	$(progress_script) -- report $(addprefix -m ,$(progress_modules)) --proto-file=$(realpath $(progress_output_dir))/bp2build-progress.pb > $(progress_output_dir)/progress_report.txt

$(progress_targets): report.%:
	mkdir -p $(progress_output_dir)
	$(progress_script) -- graph -m $* > $(progress_output_dir)/$*_graph.dot
