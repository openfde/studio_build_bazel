#!/usr/bin/env python3


def main() -> None:
  with open("out/soong/build.ninja", "r") as buildninja:
    collecting: list[str] = []
    for line in buildninja:
      if line == "# Module:  adbd\n":
        collecting.append(line)
      else:
        if collecting:
          if line.startswith("# # # # # # #"):
            collecting.append(line)
            print(''.join(collecting))
            collecting.clear()
          else:
            collecting.append(line)


if __name__ == "__main__":
  main()
