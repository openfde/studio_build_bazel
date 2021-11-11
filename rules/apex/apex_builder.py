import argparse
import os
import shutil
import subprocess
import sys
import tempfile

def _create_apex(args, work_dir):

    image_apex_dir = "image.apex"

    input_dir = os.path.join(work_dir, image_apex_dir)
    os.makedirs(input_dir, exist_ok=True)
    input_files_manifest = open(args.apex_input_file_manifest, 'r')
    input_files_lines = input_files_manifest.readlines()
    for line in input_files_lines:
      apex_dirname, apex_basename, bazel_out_file = line.strip().split(",")
      #print(apex_dirname, apex_basename, bazel_out_file)

      full_apex_dirname = "/".join([input_dir, apex_dirname])
      os.makedirs(full_apex_dirname, exist_ok=True)

      full_apex_filepath = "/".join([input_dir, apex_dirname, apex_basename])
      print("Symlink" if os.path.islink(bazel_out_file) else "Actual file")
      shutil.copyfile(bazel_out_file, full_apex_filepath, follow_symlinks=False)

    cmd = [os.path.join(args.apexer_tool_path, 'apexer')]
    cmd.append('--verbose')
    cmd.append('--force')
    cmd.append('--include_build_info')
    cmd.extend(['--manifest', args.manifest])
    cmd.extend(['--file_contexts', args.file_contexts])
    cmd.extend(['--canned_fs_config', args.canned_fs_config])
    cmd.extend(['--key', args.key])
    cmd.extend(['--pubkey', args.pubkey])
    cmd.extend(['--payload_type', 'image'])
    cmd.extend(['--target_sdk_version', '10000'])
    cmd.extend(['--min_sdk_version', args.min_sdk_version])
    cmd.extend(['--payload_fs_type', 'ext4'])
    cmd.extend(['--apexer_tool_path', args.apexer_tool_path])

    if args.android_manifest != None:
        cmd.extend(['--android_manifest', args.android_manifest])

    cmd.append(input_dir)
    cmd.append(args.apex_output)

    popen = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    popen.wait()
    output = popen.stdout.read()
    print(output)

    return True


def _parse_args(argv):
  parser = argparse.ArgumentParser(description='Build an APEX file')
  
  parser.add_argument(
      '--manifest',
      default='apex_manifest.pb',
      help='path to the APEX manifest file (.pb)')
  parser.add_argument(
      '--apex_output',
      required=True,
      help='path to the APEX image file')
  parser.add_argument(
      '--apex_input_file_manifest',
      required=True,
      help='path to the APEX input files manifest file')    
  parser.add_argument(
      '--android_manifest',
      help='path to the AndroidManifest file. If omitted, a default one is created and used')
  parser.add_argument(
      '--file_contexts',
      help='selinux file contexts file. Required for "image" APEXs.')
  parser.add_argument(
      '--canned_fs_config',
      help='canned_fs_config specifies uid/gid/mode of files. Required for ' +
      '"image" APEXS.')
  parser.add_argument(
      '--key', help='path to the private key file. Required for "image" APEXs.')
  parser.add_argument(
      '--pubkey',
      help='path to the public key file. Used to bundle the public key in APEX for testing.')
  parser.add_argument(
      '--apexer_tool_path',
      required=True,
      help="""A list of directories containing all the tools used by apexer (e.g.
                              mke2fs, avbtool, etc.) separated by ':'. Can also be set using the
                              APEXER_TOOL_PATH environment variable""")
  parser.add_argument(
      '--min_sdk_version',
      required=False,
      help='Default Min SDK version to use for AndroidManifest.xml')  
  
  return parser.parse_args(argv)

def main(argv):
  args = _parse_args(argv)
  
  with tempfile.TemporaryDirectory() as work_dir:
    success = _create_apex(args, work_dir)

  if not success:
    sys.exit(1)

if __name__ == '__main__':
  main(sys.argv[1:])