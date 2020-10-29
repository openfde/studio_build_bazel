# Android Build System Concepts

This document provides high level explanations and mapping of the build system
concepts in the current Android build system and Bazel.

## High level components

<table>
  <tr>
    <th>Android build system component</th>
    <th>Description</th>
    <th>Mapping to Bazel concepts</th>
  </tr>
  <tr>
    <td>Blueprint</td>
    <td>
      <ul>
        <li>Build definition syntax</li>
        <li>Build syntax parser</li>
        <li>Internal data structures like Modules/Variations/Context/Scope</li>
        <li>Ninja file generator</li>
      </ul>
    </td>
    <td>
      <ul>
        <li>Equivalent to Starlark in Bazel</li>
        <li>Loading phase (parse BUILD files)</li>
        <li>Post-analysis phase (prepare action graph for execution)</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td>Kati</td>
    <td>
      <ul>
        <li>Make-compatible front-end</li>
        <li>Encodes build logic in <code>.mk</code> scripts</li>
        <li>Declares buildable units in Android.mk</li>
        <li>Generates Ninja file directly</li>
      </ul>
    </td>
    <td>
      <ul>
        <li>Loading and analysis phase</li>
        <li>Equivalent to the <code>bazel build --nobuild //...</code> command</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td>Soong</td>
    <td>
      <ul>
        <li>Bazel-like front-end</li>
        <li>Encodes build logic in Go</li>
        <li>Declares build units in <code>Android.bp</code>, parsed by Blueprint</li>
        <li>Uses Blueprint to generate Ninja file</li>
        <li>Generates a .mk file with prebuilt module stubs to Kati</li>
      </ul>
    </td>
    <td>
      <ul>
        <li>Loading and analysis phase</li>
        <li>Equivalent to the <code>bazel build --nobuild</code> command</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td>Ninja</td>
    <td>
      <ul>
        <li>Serialized command line action graph executor</li>
        <li>Executes Ninja graph generated from Kati and Soong</li>
      </ul>
    </td>
    <td>
      <ul>
        <li>Equivalent to Bazel's execution phase</li>
        <li>Equivalent to the <code>bazel build</code> command</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td>atest</td>
    <td>Test executor and orchestrator</td>
    <td>
      Equivalent to the <code>bazel test</code> command.
    </td>
  </tr>
  <tr>
    <td>&lt;script&gt;.sh</td>
    <td>Running arbitrary scripts in AOSP</td>
    <td>Equivalent to the <code>bazel run</code> command</td>
  </tr>
  <tr>
    <td>Make (replaced in-place by Kati)</td>
    <td>Entire build system
    </td>
    <td>Loading, analysis, execution</td>
  </tr>
</table>
