package com.bazel.example;

import com.jarjar.bazel.example.HelloJarjar;
import com.jarjar.bazel.example_lib.HelloLib;

public class UsesJarjarOutput {
  public static void main(String[] args) {
    HelloJarjar.hello();
    System.out.println("Library says: " + HelloLib.libValue());
  }
}
