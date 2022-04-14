load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def decorate_test_func(func):
    def decorated_func(ctx):
        env = analysistest.begin(ctx)
        func(ctx, env)
        return analysistest.end(env)

    return decorate_test_func

def wrap_test(test_func, rule_func):
    def wrap_test():
        rule_func()
        test_func(
            name = test_func.name,
            target_under_test = ":" + test_func.name + "_subject",
        )

    return wrap_test

# test_func_dicts should be of the form:
# [{func: <test logic as a function>, rule: <the rule to operate on>}, ...]
# test functions should be of the form: def foo(ctx, env)
def generate_test_suite(name, test_func_maps):
    final_test_funcs = []
    test_names = []
    for test_func_map in test_func_maps:
        test_func_impl = test_func_map["func"]
        test_rule = test_func_map["rule"]

        decorated_func = decorate_test_func(test_func_impl)
        test_func = analysistest.make(decorated_func)
        test_func.name = test_func_impl.name + "_test"
        wrapped_test = wrap_test(test_func, test_rule)
        final_test_funcs += wrapped_test
        test_names += ":" + test_func.name
    for func in final_test_funcs:
        func()
    native.test_suite(
        name = name,
        tests = test_names,
    )
