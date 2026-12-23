#!/bin/bash

runCustomGradleFile() {

  init_script="$(mktemp /dev/shm/kotlinc-init.XXXXXX.gradle.kts)"

  trap 'rm -f "$init_script"' EXIT

  cat <<'EOF' >"$init_script"
import org.gradle.api.tasks.JavaExec
import org.gradle.api.tasks.SourceSetContainer

val targetDirPath = providers.gradleProperty("targetDir").orNull
    ?: System.getProperty("user.dir")
val customMain = providers.gradleProperty("mainClass").orNull
val targetDir = java.io.File(targetDirPath).canonicalFile

allprojects {
    afterEvaluate {
        if (projectDir.canonicalFile == targetDir && customMain != null) {
            val mainSourceSet = extensions
                .findByType(SourceSetContainer::class.java)
                ?.findByName("main") ?: return@afterEvaluate

            tasks.register("runCustom", JavaExec::class.java) {
                classpath = mainSourceSet.runtimeClasspath
                mainClass.set(customMain)
                workingDir = projectDir
            }
        }
    }
}
EOF

  gradle -I "$init_script" runCustom -PtargetDir="${build_gradle_path:-$PWD}" -PmainClass="$1"

}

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

echo "app working dir : $build_gradle_path"
cd "$build_gradle_path"

arg="$(echo "$isGradleBased" | grep -o "\(test\|main\)")"

# custum file run logic
if [[ "$arg" == "main" ]] && [[ -f "$build_gradle_path/build.gradle.kts" ]]; then
  build_gradle_file="$(realpath "$build_gradle_path/build.gradle.kts")"
  main_class="$(grep "mainClass \+= \+" "$build_gradle_file" | grep -o "\"[^\"]\+\"" | sed -e 's#^"##g' -e 's#"$##g')"
  if [[ ! -z "$main_class" ]]; then
    package_name="$(grep "package" "$2" | cut -d ' ' -f2)"
    named_id="$(sed -e 's#^\.##g' <<<"$package_name.$(grep -o "@file:JvmName.\+" "$2" | grep -o "\"[^\"]\+\"" | sed -e 's#^"##g' -e 's#"$##g')")"
    first_id="$(sed -e 's#^\.##g' <<<"$package_name.$(grep -o "[^\/]\+$" <<<"$2" | sed -e 's#.kt#Kt#g')")"
    second_id="$(sed -e 's#^\.##g' <<<"$package_name.$(grep -o "[^\/]\+$" <<<"$2" | sed -e 's#.kt##g')")"
    if [[ "$named_id" != "$main_class" ]] && [[ "$first_id" != "$main_class" ]] && [[ "$second_id" != "$main_class" ]]; then
      if [[ "$named_id" != "$package_name." ]] && [[ ! -z "$named_id" ]]; then
        echo "Trying : \"$named_id\""
        runCustomGradleFile "$named_id"
        status="$?"
        (($status > 0)) || exit
      fi
      echo "Trying : \"$first_id\""
      runCustomGradleFile "$first_id"
      status="$?"
      (($status > 0)) && {
        clear
        echo "Failed : \"$first_id\""
        echo "Trying : \"$second_id\""
        runCustomGradleFile "$second_id"
      }
      exit
    fi
  fi
fi

arg="$(echo $arg | sed -s 's/main/run/g')"
gradle "$arg"
