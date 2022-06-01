filegroup(
    name = "GenClass",
    srcs = ["java_tools/GenClass_deploy.jar"],
    visibility = ["//visibility:public"],
)

filegroup(
    name = "jacoco_coverage_runner_filegroup",
    srcs = ["java_tools/JacocoCoverage_jarjar_deploy.jar"],
    visibility = ["//visibility:public"],
)

java_import(
    name = "jacoco_coverage_runner",
    jars = ["java_tools/JacocoCoverage_jarjar_deploy.jar"],
)

filegroup(
    name = "JacocoCoverage",
    srcs = ["java_tools/JacocoCoverage_jarjar_deploy.jar"],
    visibility = ["//visibility:public"],
)

filegroup(
    name = "JavaBuilder",
    srcs = ["java_tools/JavaBuilder_deploy.jar"],
    visibility = ["//visibility:public"],
)

filegroup(
    name = "Runner",
    srcs = ["java_tools/Runner_deploy.jar"],
    visibility = ["//visibility:public"],
)

filegroup(
    name = "VanillaJavaBuilder",
    srcs = ["java_tools/VanillaJavaBuilder_deploy.jar"],
    visibility = ["//visibility:public"],
)

filegroup(
    name = "Turbine",
    srcs = ["java_tools/turbine_direct_binary_deploy.jar"],
    visibility = ["//visibility:public"],
)

filegroup(
    name = "TurbineDirect",
    srcs = ["java_tools/turbine_direct_binary_deploy.jar"],
    visibility = ["//visibility:public"],
)

alias(
    name = "proguard",
    actual = ":fail",
    visibility = ["//visibility:public"],
)

alias(
    name = "javac_jar",
    actual = ":fail",
    visibility = ["//visibility:public"],
)

alias(
    name = "jdk_compiler_jar",
    actual = ":fail",
    visibility = ["//visibility:public"],
)

alias(
    name = "java_compiler_jar",
    actual = ":fail",
    visibility = ["//visibility:public"],
)

sh_binary(
    name = "fail",
    srcs = ["fail.sh"],
    visibility = ["//visibility:public"],
)
