package com.jarjar.example;

import com.jarjar.example.HelloWorld;
import com.bazel.example_lib.HelloLib;

public class HelloJarjar {
  public static void hello() {
    System.out.println("Hello jarjar!");
    System.out.println("Library says: " + HelloLib.libValue());
  }
}
