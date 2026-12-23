#!/bin/bash

runFile() {
  kotlinc "$2" -include-runtime -d /dev/shm/main.jar &
  pid=$!

  sign="-"

  while [[ -d "/proc/$pid" ]]; do
    echo -ne "\r$sign compiling code"
    case "$sign" in
    "|")
      sign="/"
      ;;
    "/")
      sign="-"
      ;;
    "-")
      sign="\\"
      ;;
    "\\")
      sign="|"
      ;;
    esac

    sleep 0.1
  done

  echo -ne "\rcompilation complete        \n"

  cd /dev/shm/
  kotlin main.jar
  cd "$1"
  rm /dev/shm/main.jar

}

isGradleBased="$(echo "$1" | grep -o "src/\(main\|test\)/kotlin")"
[[ -z "$isGradleBased" ]] || {
  build_gradle_path="$(grep -o "src/\(main\|test\)/kotlin/[a-zA-Z\.\/]*" <<<"$1")"
  build_gradle_path="${1%$build_gradle_path}"
  while [[ ! -z "$build_gradle_path" ]] &&
    [[ "$build_gradle_path" != "$HOME" ]] &&
    [[ ! -f "$build_gradle_path/build.gradle.kts" ]] &&
    [[ ! -f "$build_gradle_path/build.gradle" ]]; do
    build_gradle_path="$(dirname "$build_gradle_path")"
  done
  if [[ -z "$build_gradle_path" ]] || [[ "$build_gradle_path" == "$HOME" ]] || [[ "$build_gradle_path" == "/" ]]; then
    isGradleBased=""
  fi
}

if [[ -z "$isGradleBased" ]]; then
  runFile "$1" "$2"
  exit
fi

arg="$(echo $isGradleBased | grep -o "\(test\|main\)")"
arg="$(echo $arg | sed -s 's/main/run/g')"

echo "app working dir : $build_gradle_path"
cd "$build_gradle_path"
gradle "$arg"
