import shutil
import sys

def main():
    args = sys.argv[1:]
    midpoint = len(args) // 2
    if len(args) % 2 != 1 or args[midpoint] != "--":
        sys.exit("Number of source files must equal number of destination files.")

    for f, t in zip(args[:midpoint], args[midpoint+1:]):
        shutil.copy2(f, t)

if __name__ == "__main__":
    main()
