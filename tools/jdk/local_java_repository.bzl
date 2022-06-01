"""Rules for importing and registering a local JDK."""

def _local_java_repository_impl(repository_ctx):
    """Repository rule local_java_repository implementation.

    Args:
      repository_ctx: repository context
    """
    local_java_runtime_macro = """
config_setting(
    name = "{name}_name_setting",
    values = {{"java_runtime_version": "{name}"}},
    visibility = ["//visibility:private"],
)
toolchain(
    name = "runtime_toolchain_definition",
    target_settings = [":{name}_name_setting"],
    toolchain_type = "@bazel_tools//tools/jdk:runtime_toolchain_type",
    toolchain = "jdk",
)

default_java_toolchain(
    name = "{name}_toolchain_java{version}",
    configuration = {{
        "jvm_opts" : [
            # Compact strings make JavaBuilder slightly slower.
            "-XX:-CompactStrings",
        ] + BASE_JDK9_JVM_OPTS,
        "turbine_jvm_opts" : [
            # Turbine is not a worker and parallel GC is faster for short-lived programs.
            "-XX:+UseParallelOldGC",
        ],
    }},
    source_version = "{version}",
    target_version = "{version}",
    java_runtime = "jdk",
)

""".format(name = repository_ctx.name, version = repository_ctx.attr.version)

    repository_ctx.file(
        "BUILD.bazel",
        'load("@bazel_tools//tools/jdk:default_java_toolchain.bzl", "default_java_toolchain", "BASE_JDK9_JVM_OPTS")\n' +
        repository_ctx.read(repository_ctx.path(repository_ctx.attr.build_file)) +
        local_java_runtime_macro,
    )

    # Symlink all files
    for file in repository_ctx.path(repository_ctx.attr.java_home).readdir():
        repository_ctx.symlink(file, file.basename)

_local_java_repository_rule = repository_rule(
    implementation = _local_java_repository_impl,
    local = True,
    configure = True,
    attrs = {
        "java_home": attr.string(),
        "version": attr.string(),
        "build_file": attr.label(),
    },
)

def local_java_repository(name, java_home, version = "", build_file = None):
    """Registers a runtime toolchain and compile toolchain for local JDK.

    Args:
      name: A unique name for this rule.
      java_home: Location of the JDK imported.
      build_file: optionally BUILD file template
      version: optionally java version
    """
    _local_java_repository_rule(name = name, java_home = java_home, version = version, build_file = build_file)
    native.register_toolchains("@" + name + "//:runtime_toolchain_definition")
    native.register_toolchains("@" + name + "//:" + name + "_toolchain_java" + version + "_definition")
