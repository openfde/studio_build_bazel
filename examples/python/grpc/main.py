try:
    import grpc
    print("import grpc                                -- SUCCESS")
    print("    " + str(dir(grpc)))
except ImportError:
    print("import grpc                                -- FAILED")


try:
    from grpc import commands
    print("from grpc import commands                  -- SUCCESS")
    print("    " + str(dir(commands)))
except ImportError:
    print("from grpc import commands                  -- FAILED")

try:
    import grpcio.grpc_version
    print("import grpcio.grpc_version                 -- SUCCESS")
    print("    " + str(dir(grpcio.grpc_version)))
except ImportError:
    print("import grpcio.grpc_version                 -- FAILED")

try:
    import grpc.src.python.grpcio.grpc_version
    print("import grpc.src.python.grpcio.grpc_version -- SUCCESS")
    print("    " + str(dir(grpc.src.python.grpcio.grpc_version)))
except ImportError:
    print("import grpc.src.python.grpcio.grpc_version -- FAILED")

