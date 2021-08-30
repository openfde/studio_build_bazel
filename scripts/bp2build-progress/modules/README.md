Generate bazel query dot files in this directory with:

```sh
bazel query --config=queryview \
   'let d = deps(<queryview target>) in $d - kind(.*prebuilt.*, $d) - kind(.*license.*, $d) - kind(.*_defaults, $d)' \ 
     --output=graph --graph:factored=false > graph.in*'
```

Note: ensure that `--graph:factored=false` is used so that every target has its own node.
