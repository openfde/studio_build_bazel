import os
print("PYTHONPATH: " + os.environ["PYTHONPATH"])

import main2
main2.func_in_main2()

import lib
lib.func_in_lib()
