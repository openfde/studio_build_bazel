import os


print(os.environ["PYTHONPATH"])

import main2
import test_pb2
#import google.protobuf.text_format as text_format

main2.func_in_main2()


#message = test_pb2.ExampleMessage()
#message.name = "Test name!"
#message.other_field = "asdf"

#print(text_format.MessageToString(message))
