load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load(":bootclasspath.bzl", "bootclasspath")
load(":rules.bzl", "java_import")
load(":java_system_modules.bzl", "java_system_modules")

def _bootclasspath_test_impl(ctx):
    env = analysistest.begin(ctx)
    bootclasspath_target = analysistest.target_under_test(env)

    asserts.true(
        env,
        java_common.BootClassPathInfo in bootclasspath_target,
        "Expected BootClassPathInfo in bootclasspath providers.",
    )
    return analysistest.end(env)

bootclasspath_test = analysistest.make(
    _bootclasspath_test_impl,
)

def test_bootclasspath_provider():
    name = "test_bootclasspath_provider"
    import_target = ":" + name + "_import"
    system_target = ":" + name + "_jsm"
    bootclasspath(
        name = name + "_target",
        bootclasspath = [import_target],
        system = system_target,
        auxiliary = [import_target],
        tags = ["manual"],
    )
    bootclasspath_test(
        name = name,
        target_under_test = name + "_target",
    )
    java_system_modules(
        name = name + "_jsm",
        deps = [import_target],
        tags = ["manual"],
    )
    java_import(
        name = import_target[1:],
        jars = ["some_jar.jar"],
        tags = ["manual"],
    )
    return name

def bootclasspath_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            test_bootclasspath_provider(),
        ],
    )
