package com.bazel.example;

import com.jarjar.bazel.example.HelloJarjar;
import com.bazel.example.HelloWorld;

public class UsesJarjarOutput {
  public static void main(String[] args) {
    HelloJarjar.hello();
    System.out.println("Original library says: " + com.bazel.example_lib.HelloLib.libValue());
    System.out.println("Jarjar-ed lbrary says: " + com.jarjar.bazel.example_lib.HelloLib.libValue());
  }
}
