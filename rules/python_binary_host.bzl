def python_binary_host(name, **kwargs):
    # Copy py3wrapper.sh template
    native.genrule(
        name = "copy_py3wrapper_%s" % name,
        cmd = "sed \"s/%STRICT%/1/g; s/%VERSION%/3/g\" $< > $@ && chmod a+x $@",
        outs = ["%s_py3wrapper.sh" % name],
        srcs = [
            "@bazel_tools//tools/python:pywrapper_template.txt",
        ],
    )

    # Copy stub script template
    native.genrule(
        name = "copy_stub_script_%s" % name,
        cmd = "sed \"s=%%shebang%%=#!/usr/bin/env python3=g; \
s=%%python_binary%%=../%s_py3wrapper.sh=g; \
s/%%is_zipfile%%/False/g; \
s/%%workspace_name%%/__main__/g; \
s/%%enable_host_version_warning%%/False/g; \
s/%%python_version_from_config%%/\"3\"/g; \
s/%%python_version_from_attr%%/\"3\"/g; \
s/%%python_version_specified_explicitly%%/False/g; \
s/%%target%%/%s/g; \
s/%%imports%%//g; \
s/%%import_all%%/False/g;\" $< > $@ && \
rm -rf $@.runfiles && \
cd $$(dirname $@) && \
rm -f %s && \
echo -e \"#!/bin/sh\\x0A\
    if [ ! -e $@.runfiles ] ; then \\x0A\
        $(location @bazel_tools//tools/zip:zipper) x $$(dirname $@)/%s.zip -d $@.runfiles\\x0A\
        mv $@.runfiles/runfiles/* $@.runfiles && rm -rf $@.runfiles/runfiles\\x0A\
    fi\\x0A\
    ./$@ \\x24@\\x0A\" > %s && \
chmod a+rx %s && \
chmod a+rx %s_stub" % (name, name, name, name, name, name, name),
        outs = ["%s_stub" % name],
        srcs = [
            "//build/bazel/rules:python_stub_template.txt",
        ],
        tools = ["@bazel_tools//tools/zip:zipper"],
    )

    native.genrule(
        name = "sed_main_%s" % name,
        cmd = "touch $@ && sed \"s=%%main%%=__main__/$(SRCS)=g\" $$(dirname $@)/%s_stub > $@ && cp $@ $$(dirname $@)/%s_stub" % (name, name),
        outs = ["%s_sed_main.done" % name],
        srcs = [kwargs["main"]],
        tools = ["%s_stub" % name],
    )

    data = []
    if "data" in kwargs:
        data = kwargs["data"]
    data.append("copy_py3wrapper_%s" % name)
    data.append("copy_stub_script_%s" % name)
    data.append("sed_main_%s" % name)
    native.py_binary(name = name, **kwargs)
