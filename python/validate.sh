#!/bin/bash

# example: odev validate python

# get script location
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SUBCOMMAND="$(basename "${BASH_SOURCE[0]}" .sh)"

# derive from SCRIPT_DIR
CLI_NAME="odev"
COMMAND="$(basename "$SCRIPT_DIR")"
ODEV_PATH="${ODEV_PATH:-"$(dirname "$SCRIPT_DIR")"}"

# get hostname
url="${HOSTNAME}"
hostname="${url%%.*}"

# format
bold=$(tput bold)
italic=$(tput sitm 2>/dev/null || true)
normal=$(tput sgr0)

# constants
COLOR_PASSED=$($ODEV_PATH/src/constant_get.sh $ODEV_PATH COLOR_PASSED)
CMDB_PATH="$(eval echo "$("$ODEV_PATH/src/read_yml.py" --db "$ODEV_PATH/vars.yml" paths cmdb)")"
PROJECTS_PATH="$(python3 "$ODEV_PATH/src/odev_path.py" projects)" || exit 1
WORKFLOWS_PATH="$ODEV_PATH/submodules/workflows"
WORKFLOWS_USER_PATH="$(python3 "$ODEV_PATH/src/odev_path.py" workflows)" || exit 1

# check on users
# ...

# check on tools
# ...

# set projects folder
# Project setup is handled by odev create below.

# set KEY
KEY="$(printf '%s_%s' "$COMMAND" "$SUBCOMMAND" | tr '[:lower:]' '[:upper:]')"

# get cmd_spec.sh path
target="$(readlink -f "${BASH_SOURCE[0]}")"
CMD_SPEC_PATH="$(dirname "$target")"

# read command description, command flags, and mandatory flags
command_description="$("$ODEV_PATH/src/cmd_description_read.sh" "$ODEV_PATH" "$KEY" --db "$CMD_SPEC_PATH/cmd_spec.sh")"
mapfile -t flags < <("$ODEV_PATH/src/cmd_flags_read.sh" "$ODEV_PATH" "$KEY" --db "$CMD_SPEC_PATH/cmd_spec.sh")
mandatory_flags="$("$ODEV_PATH/src/cmd_mandatory_flags_read.sh" "$ODEV_PATH" "$KEY" --db "$CMD_SPEC_PATH/cmd_spec.sh")"

# (maybe) print help
print_range="0"
print_default="0"
print_both="0"
"$ODEV_PATH/src/cmd_help_print.sh" --maybe \
  "$CLI_NAME" "$COMMAND" "$SUBCOMMAND" "$command_description" \
  "$print_range" "$print_default" "$print_both" \
  "${flags[@]}" -- "$@" && exit 0 || true

# check on existing folder
"$ODEV_PATH/src/odev_path_check.sh" "$PROJECTS_PATH" write || exit 1

# parse flags
parsed_flags="$("$ODEV_PATH/src/cmd_parse.sh" --params "${flags[@]}" -- "$@")" || exit 1

# run interactive prompt
parsed_flags="$("$ODEV_PATH/src/cmd_prompt.sh" --required "$mandatory_flags" --params "${flags[@]}" -- "$parsed_flags")" || exit 1

# read flags
if [[ -n "$parsed_flags" ]]; then
  declare -A V
  while IFS='=' read -r k v; do
    V["$k"]="$v"
  done <<< "$parsed_flags"
fi

# assign flags
# ...

# replace spaces with "_"
# ...

# check on flags
# ...

# set command flags
# ...

# derived
name="validate_$(python3 -c 'import uuid; print(uuid.uuid4().hex)')" || exit 1
project_path="$PROJECTS_PATH/$SUBCOMMAND/$name"

# create
echo "odev create python --project $name --push 0"
odev create python --project "$name" --push 0 || exit 1

# Remove only this temporary local project, including after a later failure.
trap 'rm -rf -- "$project_path"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
sleep 1

# create configuration
mkdir -p "$project_path/configs" || exit 1
cat > "$project_path/configs/config_001.json" <<'EOFCONFIG' || exit 1
{
  "matrix_size": 3,
  "precision": "float64",
  "a_value": 1.0,
  "b_value": 2.0
}
EOFCONFIG

# build
echo "odev build python --project $name"
odev build python --project "$name" || exit 1
sleep 1

# run
echo "odev run python --project $name --config 1"
odev run python --project "$name" --config 1 || exit 1
sleep 1

# print
echo -e "${COLOR_PASSED}✓${normal} odev validate python"
