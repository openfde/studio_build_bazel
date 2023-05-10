load("@bazel_skylib//lib:unittest.bzl", "analysistest")
load(":type_validation.bzl", "validate_type")

def _load_time_test_impl(ctx):
    env = analysistest.begin(ctx)
    if not ctx.attr.passing:
        analysistest.fail(env, ctx.attr.message)
    return analysistest.end(env)

_load_time_raw_test = analysistest.make(
    _load_time_test_impl,
    attrs = {
        "passing": attr.bool(),
        "message": attr.string(),
    },
)

def _load_time_test(*, name, passing, message = ""):
    _load_time_raw_test(
        name = name,
        passing = passing,
        message = message,
        # target_under_test is required but unused
        target_under_test = "//build/bazel/utils:always_on_config_setting",
    )

def _test_string_success():
    test_name = "test_string_success"
    data = "hello, world"
    schema = {"type": "string"}
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message == "",
        message = message,
    )
    return test_name

def _test_type_failure():
    test_name = "test_type_failure"
    data = 5
    schema = {"type": "string"}
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message != "",
        message = "Returned success when expecting failure",
    )
    return test_name

def _test_or_success():
    test_name = "test_or_success"
    data = "hello, world"
    schema = {"or": [
        {"type": "int"},
        {"type": "string"},
    ]}
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message == "",
        message = message,
    )
    return test_name

def _test_or_failure():
    test_name = "test_or_failure"
    data = 3.5
    schema = {"or": [
        {"type": "int"},
        {"type": "string"},
    ]}
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message != "",
        message = "returned success when expecting failure",
    )
    return test_name

def _list_of_strings_success():
    test_name = "list_of_strings_success"
    data = ["a", "b"]
    schema = {
        "type": "list",
        "of": {"type": "string"},
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message == "",
        message = message,
    )
    return test_name

def _list_of_strings_failure():
    test_name = "list_of_strings_failure"
    data = ["a", 5, "b"]
    schema = {
        "type": "list",
        "of": {"type": "string"},
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message != "",
        message = "Returned success when expecting failure",
    )
    return test_name

def _dict_success():
    test_name = "dict_success"
    data = {
        "foo": 5,
        "bar": "baz",
        "qux": 3.5,
    }
    schema = {
        "type": "dict",
        "required_keys": {
            "foo": {"type": "int"},
            "bar": {"type": "string"},
        },
        "optional_keys": {
            "qux": {"type": "float"},
        },
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message == "",
        message = message,
    )
    return test_name

def _dict_missing_required_key():
    test_name = "dict_missing_required_key"
    data = {
        "foo": 5,
    }
    schema = {
        "type": "dict",
        "required_keys": {
            "foo": {"type": "int"},
            "bar": {"type": "string"},
        },
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message != "",
        message = "Returned success when expecting failure",
    )
    return test_name

def _dict_extra_keys():
    test_name = "dict_extra_keys"
    data = {
        "foo": 5,
        "bar": "hello",
        "baz": 3.5,
    }
    schema = {
        "type": "dict",
        "required_keys": {
            "foo": {"type": "int"},
        },
        "optional_keys": {
            "bar": {"type": "string"},
        },
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message != "",
        message = "Returned success when expecting failure",
    )
    return test_name

def _dict_generic_keys_success():
    test_name = "dict_generic_keys_success"
    data = {
        "foo": 5,
        "bar": "hello",
    }
    schema = {
        "type": "dict",
        "keys": {"type": "string"},
        "values": {
            "or": [
                {"type": "string"},
                {"type": "int"},
            ],
        },
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message == "",
        message = message,
    )
    return test_name

def _dict_generic_keys_failure():
    test_name = "dict_generic_keys_failure"
    data = {
        "foo": 5,
        "bar": "hello",
        "baz": 3.5,
    }
    schema = {
        "type": "dict",
        "keys": {"type": "string"},
        "values": {
            "or": [
                {"type": "string"},
                {"type": "int"},
            ],
        },
    }
    message = validate_type(data, schema)
    _load_time_test(
        name = test_name,
        passing = message != "",
        message = "returned success when expecting failure",
    )
    return test_name

def type_validation_test_suite(name):
    native.test_suite(
        name = name,
        tests = [
            _test_string_success(),
            _test_type_failure(),
            _test_or_success(),
            _test_or_failure(),
            _list_of_strings_success(),
            _list_of_strings_failure(),
            _dict_success(),
            _dict_missing_required_key(),
            _dict_extra_keys(),
            _dict_generic_keys_success(),
            _dict_generic_keys_failure(),
        ],
    )
