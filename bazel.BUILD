load(
    "@lunch//:env.bzl",
    "COMBINED_NINJA",
    "KATI_NINJA",
    "PACKAGE_NINJA",
    "SOONG_NINJA",
    "TARGET_BUILD_VARIANT",
    "TARGET_PRODUCT",
)

ninja_graph(
    name = "combined_graph",
    main = COMBINED_NINJA,
    # This assumes that --skip-make is *not* used, so the Kati and Package files exists.
    ninja_srcs = [
        KATI_NINJA,
        PACKAGE_NINJA,
        SOONG_NINJA,
    ],
    # TODO(b/171012031): Stop hardcoding "out/".
    output_root = "out",
    output_root_input_dirs = [
        "bazel/output/execroot/sourceroot",
        "bazel/output/execroot/bazel_tools",
        ".module_paths",
        "soong/.bootstrap",
        "soong/.minibootstrap",
    ],
    # These files are created externally of the Ninja action graph, for
    # example, when Kati parses the product configuration Make files to
    # create soong/soong.variables.
    #
    # Since these aren't created by actions in the ninja_graph .ninja
    # inputs, Bazel will fail with missing inputs while executing
    # ninja_build. output_root_inputs allowlists these files for Bazel to
    # symlink them into the execution root, treating them as source files
    # in the output directory (toplevel_output_directories).
    output_root_inputs = [
        "build_date.txt",
        "empty",
        "soong/build_number.txt",
        "soong/dexpreopt.config",
        "soong/soong.variables",
    ],
)

ninja_build(
    name = "%s-%s" % (TARGET_PRODUCT, TARGET_BUILD_VARIANT),
    ninja_graph = ":combined_graph",
    output_groups = {
        "droid": ["droid"],
        # TODO(b/160568333): Stop hardcoding output groups statically for Ninja targets.
        # libc is declared here to support CI builds running USE_BAZEL=1 USE_BAZEL_ANALYSIS=1 m libc
        "libc": ["libc"],
    },
)

filegroup(
    name = "external_golang-protobuf",
    srcs = glob(["external/golang-protobuf/**"]),
    visibility = ["//build/soong:__pkg__"],
)

filegroup(
    name = "prebuilts_go",
    srcs = glob(["prebuilts/go/**"]),
    visibility = ["//build/soong:__pkg__"],
)

filegroup(
    name = "prebuilts_build-tools",
    srcs = glob(["prebuilts/build-tools/**"]),
    visibility = ["//build/soong:__pkg__"],
)

filegroup(
    name = "prebuilts_bazel",
    srcs = glob(["prebuilts/bazel/**"]),
    visibility = ["//build/soong:__pkg__"],
)

filegroup(
    name = "prebuilts_jdk",
    srcs = glob(["prebuilts/jdk/**"]),
    visibility = ["//build/soong:__pkg__"],
)

filegroup(
    name = "bazel-test-deps",
    srcs = [
        "WORKSPACE",
        "tools/bazel",
    ],
    visibility = ["//build/soong:__pkg__"],
)

platform(
    name = "platform",
    constraint_values = [
        "@bazel_tools//platforms:linux",
        "@bazel_tools//platforms:x86_64",
    ],

    # The SHA-256 checksum is cribbed from Bazel's own tests
    remote_execution_properties = """
        properties: {
          name: "container-image"
          value:"docker://gcr.io/bazel-public/ubuntu1804-bazel-java11@sha256:378a599b562a25aa3aa1573d784e344b317365476e8cbc0c01c4d82046247e07"
        }
        properties {
           name: "OSFamily"
           value:  "Linux"
        }
        properties {
           name: "gceMachineType"
           value: "e2-highcpu-32"
        }
        properties {
          name: "dockerNetwork",
          value: "standard",
        }
        properties {
          name: "dockerPrivileged",
          value: "true",
        }
""",
)
