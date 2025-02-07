// Copyright 2017 The Bazel Authors. All rights reserved.
// Modifications Copyright 2024 - The Android Open Source Project
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//    http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//
// wrapper.cc: Pass args to the wrapped clang.
//
// This is a wrapper that passes the provided args to clang, with the following
// strings substituted:
// "{BAZEL_EXECUTION_ROOT}" -> $CWD
//
// The path of the compiler binary is specified with either:
//
// 1) An environment variable "WRAPPER_WRAP_BINARY".
// 2) The first argument passed to the wrapper.
//
// The environment variable is preferred in most cases as it can be propagated
// across processes. If the path set by the environment variable is also passed
// as the first argument, that argument is dropped.

#include <cstddef>
#include <spawn.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

#include <fstream>
#include <functional>
#include <iostream>
#include <memory>
#include <string>
#include <vector>

using namespace std;

static const char *kBinaryPathVarName = "WRAPPER_WRAP_BINARY";
static const char *kDebugFlagVarName = "__WRAPPER_LOG_ONLY";
static const char *kLtoObjPathFlag = "-Wl,-object_path_lto,";

namespace {

// Unescape and unquote an argument read from a line of a response file.
const string Unescape(const string &arg) {
  string result;
  auto length = arg.size();
  for (size_t i = 0; i < length; i++) {
    auto ch = arg[i];

    // If it's a backslash, consume it and append the character that follows.
    if (ch == '\\' && i + 1 < length) {
      i++;
      result.push_back(arg[i]);
      continue;
    }

    // If it's a quote, process everything up to the matching quote, unescaping
    // backslashed characters as needed.
    if (ch == '"' || ch == '\'') {
      auto quote = ch;
      i++;
      while (i != length && arg[i] != quote) {
        if (arg[i] == '\\' && i + 1 < length) {
          i++;
        }
        result.push_back(arg[i]);
        i++;
      }
      if (i == length) {
        break;
      }
      continue;
    }

    // It's a regular character.
    result.push_back(ch);
  }

  return result;
}

// Converts an array of string arguments to char *arguments.
// Note that the lifetime of the char* arguments in the returned array
// are controlled by the lifetime of the strings in args.
vector<const char *> ConvertToCArgs(const vector<string> &args) {
  vector<const char *> c_args;
  for (int i = 0; i < args.size(); i++) {
    c_args.push_back(args[i].c_str());
  }
  c_args.push_back(nullptr);
  return c_args;
}

// Spawns a subprocess for given arguments args. The first argument is used
// for the executable path.
int RunSubProcess(const vector<string> &args) {
  auto exec_argv = ConvertToCArgs(args);

  pid_t pid;
  int status = posix_spawn(&pid, args[0].c_str(), nullptr, nullptr,
                           const_cast<char **>(exec_argv.data()), nullptr);
  if (status != 0) {
    cerr << "Error forking process '" << args[0] << "': " << strerror(status)
         << endl;
    return status;
  }
  int wait_status;
  do {
    wait_status = waitpid(pid, &status, 0);
  } while ((wait_status == -1) && (errno == EINTR));
  if (wait_status < 0) {
    cerr << "Error waiting on child process '" << args[0]
         << "': " << strerror(errno) << endl;
    return wait_status;
  }
  if (WIFEXITED(status) && WEXITSTATUS(status) != 0) {
    cerr << "Error in child process '" << args[0]
         << "': " << WEXITSTATUS(status) << endl;
    return status;
  } else if (WIFSIGNALED(status)) {
    cerr << "Error in child process '" << args[0] << "': " << WTERMSIG(status)
         << endl;
    return status;
  }

  return EXIT_SUCCESS;
}

// Finds and replaces all instances of oldsub with newsub, in-place on str.
void FindAndReplace(const string &oldsub, const string &newsub, string *str) {
  int start = 0;
  while ((start = str->find(oldsub, start)) != string::npos) {
    str->replace(start, oldsub.length(), newsub);
    start += newsub.length();
  }
}

// An RAII temporary file.
class TempFile {
public:
  // Create a new temporary file using the given path template string (the same
  // form used by `mkstemp`). The file will automatically be deleted when the
  // object goes out of scope.
  static unique_ptr<TempFile> Create(const string &path_template) {
    const char *tmpDir = getenv("TMPDIR");
    if (!tmpDir) {
      tmpDir = "/tmp";
    }
    size_t size = strlen(tmpDir) + path_template.size() + 2;
    unique_ptr<char[]> path(new char[size]);
    snprintf(path.get(), size, "%s/%s", tmpDir, path_template.c_str());

    if (mkstemp(path.get()) == -1) {
      cerr << "Failed to create temporary file '" << path.get()
           << "': " << strerror(errno) << endl;
      return nullptr;
    }
    return unique_ptr<TempFile>(new TempFile(path.get()));
  }

  // Explicitly make TempFile non-copyable and movable.
  TempFile(const TempFile &) = delete;
  TempFile &operator=(const TempFile &) = delete;
  TempFile(TempFile &&) = default;
  TempFile &operator=(TempFile &&) = default;

  ~TempFile() { remove(path_.c_str()); }

  // Gets the path to the temporary file.
  string GetPath() const { return path_; }

private:
  explicit TempFile(const string &path) : path_(path) {}

  string path_;
};

static unique_ptr<TempFile> WriteResponseFile(const vector<string> &args) {
  auto response_file = TempFile::Create("wrapper_params.XXXXXX");
  ofstream response_file_stream(response_file->GetPath());

  for (const auto &arg : args) {
    // When Clang writes out a response file to communicate from driver to
    // frontend, they just quote every argument to be safe; we duplicate that
    // instead of trying to be "smarter" and only quoting when necessary.
    response_file_stream << '"';
    for (auto ch : arg) {
      if (ch == '"' || ch == '\\') {
        response_file_stream << '\\';
      }
      response_file_stream << ch;
    }
    response_file_stream << "\"\n";
  }

  response_file_stream.close();
  return response_file;
}

void ProcessArgument(const string arg, const string cwd,
                     function<void(const string &)> consumer);

bool ProcessResponseFile(const string arg, const string cwd,
                         function<void(const string &)> consumer) {
  auto path = arg.substr(1);
  ifstream original_file(path);
  // Ignore non-file args such as '@loader_path/...'
  if (!original_file.good()) {
    return false;
  }

  string arg_from_file;
  while (getline(original_file, arg_from_file)) {
    // Arguments in response files might be quoted/escaped, so we need to
    // unescape them ourselves.
    string unescaped = Unescape(arg_from_file);
    // Argument can have spaces inside. We need to split to multiple args.
    char *p = strtok(unescaped.data(), " ");
    while (p != nullptr) {
      ProcessArgument(p, cwd, consumer);
      p = strtok(nullptr, " ");
    }
  }

  return true;
}

string GetCurrentDirectory() {
  // Passing null,0 causes getcwd to allocate the buffer of the correct size.
  char *buffer = getcwd(nullptr, 0);
  string cwd(buffer);
  free(buffer);
  return cwd;
}

void ProcessArgument(const string arg, const string cwd,
                     function<void(const string &)> consumer) {
  auto new_arg = arg;
  if (arg[0] == '@') {
    if (ProcessResponseFile(arg, cwd, consumer))
      return;
  }

  FindAndReplace("{BAZEL_EXECUTION_ROOT}", cwd, &new_arg);
  consumer(new_arg);
}

void CreateFile(const string path) {
  ofstream file(path);
  if (file.is_open()) {
    file.close();
  } else {
    cerr << "Failed to create file: " << path << endl;
  }
}

} // namespace

int main(int argc, char *argv[]) {
  char *debug = getenv(kDebugFlagVarName);
  unsetenv(kDebugFlagVarName);

  const string cwd = GetCurrentDirectory();
  vector<string> processed_args = {};

  auto consumer = [&](const string &arg) { processed_args.push_back(arg); };
  for (int i = 1; i < argc; i++) {
    ProcessArgument(argv[i], cwd, consumer);
  }

  char *maybe_tool_path = getenv(kBinaryPathVarName);
  unsetenv(kBinaryPathVarName);
  string tool_path;
  if (maybe_tool_path != nullptr) {
    tool_path = maybe_tool_path;
  } else if (processed_args.size() > 0) {
    tool_path = processed_args[0];
  } else {
    cerr << "Error: expected environment variable \"" << kBinaryPathVarName
         << "\" or at least one argument for tool path, but got none." << endl;
    exit(EXIT_FAILURE);
  }
  if (tool_path == processed_args[0]) {
    processed_args.erase(processed_args.begin());
  }

  // Create an empty LTO object file when linker flag -object_path_lto is
  // detected. This is a special hack for lld64 to work with Bazel's LTO-index
  // action, when targeting macOS. lld64 will then overwrite this file with the
  // actual object. Without this file, lld64 will create a same-named directory
  // instead. For details, see
  // https://github.com/llvm/llvm-project/commit/2b2e858e9cbb1d459804f8e393ac6b90459ccb7a.
  string prefix = kLtoObjPathFlag;
  for (auto arg : processed_args) {
    if (arg.rfind(prefix, 0) == 0) {
      CreateFile(arg.substr(prefix.length()));
    }
  }

  auto response_file = WriteResponseFile(processed_args);

  // Special mode that only prints the command. Used for testing.
  if (debug) {
    cout << tool_path << endl;
    ifstream f(response_file->GetPath());
    if (f.is_open())
      cout << f.rdbuf();
    return EXIT_SUCCESS;
  }

  vector<string> invocation_args = {tool_path, "@" + response_file->GetPath()};
  return RunSubProcess(invocation_args);
}