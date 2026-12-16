#!/bin/bash

# example: odev run python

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
CMDB_PATH="$(eval echo "$("$ODEV_PATH/src/read_yml.py" --db "$ODEV_PATH/vars.yml" paths cmdb)")"
PROJECTS_PATH="$(python3 "$ODEV_PATH/src/odev_path.py" projects)" || exit 1
TMP_PATH="$("$ODEV_PATH/src/read_yml.py" --db "$ODEV_PATH/vars.yml" paths tmp)"
WORKFLOWS_PATH="$ODEV_PATH/submodules/workflows"
WORKFLOWS_USER_PATH="$(python3 "$ODEV_PATH/src/odev_path.py" workflows)" || exit 1

# functions
get_worker() {
  worker="$(scontrol show job "$job_id" --oneliner 2>/dev/null |
    sed -n 's/.* NodeList=\([^ ]*\).*/\1/p')" || worker="unavailable"
  case "$worker" in
    "(null)"|"None") worker="pending" ;;
    "") worker="unavailable" ;;
  esac
}

# check on users
# ...

# check on tools
# ...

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

# ask for the project before checking its prerequisites
parsed_flags="$("$ODEV_PATH/src/cmd_prompt.sh" --required "$mandatory_flags" --field project --params "${flags[@]}" -- "$parsed_flags")" || exit 1

# read flags
if [[ -n "$parsed_flags" ]]; then
  declare -A V
  while IFS='=' read -r k v; do
    V["$k"]="$v"
  done <<< "$parsed_flags"
fi

# assign flags
name=${V[project]}
config=${V[config]:--}
numa=${V[numa]:--}
slurm=${V[slurm]:--}

if [[ "$numa" != "-" && "$slurm" != "-" ]]; then
  python3 "$ODEV_PATH/src/odev_messages.py" --error conflicting_flags -- "--numa" "--slurm"
  exit 1
fi

# NUMA execution will be implemented in a separate development step.
if [[ "$numa" != "-" ]]; then
  echo "To be implemented"
  exit 0
fi

# replace spaces with "_"
name="${name// /_}"

# check on flags
# ...

# set command flags
# ...

# derived
PROJECT_PATH="$PROJECTS_PATH/$SUBCOMMAND/$name"

# check if exists
if [[ ! -d "$PROJECTS_PATH/$SUBCOMMAND/$name" ]]; then
  python3 "$ODEV_PATH/src/odev_messages.py" --error project_not_found -- "$name"
  exit 1
fi

# check the project's prepared Python environment
cd "$PROJECTS_PATH/$SUBCOMMAND/$name" || exit 1
if [[ ! -x .venv/bin/python ]]; then
  python3 "$ODEV_PATH/src/odev_messages.py" --error missing_prerequisite -- "odev build python --project $name"
  exit 1
fi
# check that at least one experiment configuration has been created
has_config=0
for config_file in configs/config_*.json; do
  if [[ -f "$config_file" && "$config_file" =~ ^configs/config_0*[1-9][0-9]*\.json$ ]]; then
    has_config=1
    break
  fi
done
if [[ "$has_config" == "0" ]]; then
  python3 "$ODEV_PATH/src/odev_messages.py" --error missing_prerequisite -- "odev create config --workflow python --project $name"
  exit 1
fi

# ask for configuration only after the project is ready to run
parsed_flags="$("$ODEV_PATH/src/cmd_prompt.sh" --required "$mandatory_flags" --field config --params "${flags[@]}" -- "$parsed_flags")" || exit 1
while IFS='=' read -r k v; do
  if [[ "$k" == "config" ]]; then
    config="$v"
  fi
done <<< "$parsed_flags"

# run using the project's prepared Python environment
# Resolve an index against existing files, independent of filename padding.
config="$(python3 - "$ODEV_PATH" "$config" <<'PYCONFIG'
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(sys.argv[1]) / "src"))
from odev_messages import print_message

index = sys.argv[2]
if not re.fullmatch(r"[0-9]+", index) or int(index) < 1:
    print_message("invalid_value", "--config", index, "positive integer", error=True)
    sys.exit(1)

matches = []
for path in Path("configs").glob("config_*.json"):
    match = re.fullmatch(r"config_([0-9]+)\.json", path.name)
    if path.is_file() and match and int(match[1]) == int(index):
        matches.append(str(path))
if not matches:
    print_message("file_not_found", f"configuration index {index}", error=True)
    sys.exit(1)
if len(matches) != 1:
    print_message("invalid_value", "--config", index,
                  "one matching configuration file; found " + ", ".join(sorted(matches)), error=True)
    sys.exit(1)
print(matches[0])
PYCONFIG
)" || exit 1

for file in main.py "$config"; do
  if [[ ! -f "$file" ]]; then
    python3 "$ODEV_PATH/src/odev_messages.py" --error file_not_found -- "$file"
    exit 1
  fi
done

if [[ "$slurm" != "-" ]]; then
  # check on tools
  tools=(srun)
  [[ "$slurm" == "sbatch" ]] && tools+=(sbatch)
  for tool in "${tools[@]}"; do
    installed="$("$ODEV_PATH/src/required_tools_print.sh" "$ODEV_PATH" "$tool")" || exit 1
    if [[ "$installed" == "0" ]]; then
      python3 "$ODEV_PATH/src/odev_messages.py" --error missing_tool -- "$tool"
      exit 1
    fi
  done

  # check the machine's Slurm assignment
  python3 "$ODEV_PATH/src/slurm_config_check.py" \
    --controllers "$CMDB_PATH/slurm.yml" \
    --db "${CMDB_DB_FILE:-$CMDB_PATH/$hostname.yml}" \
    --hostname "$hostname" >/dev/null || exit 1

  # refresh the project's slurm.options
  #"$ODEV_PATH/src/slurm_options_add.sh" "$PROJECT_PATH" || exit 1

  # read the project's Slurm resource options (defines the array slurm_options)
  source "$ODEV_PATH/src/slurm_options_read.sh" "$PROJECT_PATH/slurm.options" || exit 1

  # print slurm.options
  #if [[ -f "$PROJECT_PATH/slurm.options" ]]; then
  #  echo "${bold}Slurm options:${normal}"
  #  cat "$PROJECT_PATH/slurm.options"
  #  echo ""
  #fi

  # print configuration file
  #echo "${bold}Configuration file:${normal}"
  #cat "$config"
  #echo ""

  # odev-controlled Slurm settings
  job_name="$SUBCOMMAND/$name"
  working_directory="$PROJECT_PATH"
  logs_path="$PROJECT_PATH/logs"

  # set application command array for Slurm execution
  slurm_application_command=(
    "$PROJECT_PATH/.venv/bin/python"
    "$PROJECT_PATH/main.py"
    --config "$PROJECT_PATH/$config"
  )

  # run Slurm directly using the project's resource options
  if [[ "$slurm" == "srun" ]]; then
    # call slurm_srun.sh
    exec "$ODEV_PATH/src/slurm_srun.sh" \
      "$PROJECT_PATH" \
      "$job_name" \
      "${slurm_application_command[@]}"
  elif [[ "$slurm" == "sbatch" ]]; then
    # check on main.sbatch
    if [[ ! -f main.sbatch ]]; then
      python3 "$ODEV_PATH/src/odev_messages.py" --error file_not_found -- "main.sbatch"
      exit 1
    fi

    # call slurm_sbatch and capture the job ID
    job_id="$("$ODEV_PATH/src/slurm_sbatch.sh" \
      "$PROJECT_PATH" \
      "$job_name" \
      "$config" \
      "${slurm_application_command[@]}")" || exit 1

    # check the returned job ID
    if [[ ! "$job_id" =~ ^[0-9]+$ ]]; then
      python3 "$ODEV_PATH/src/odev_messages.py" --error invalid_value -- "sbatch job ID" "$job_id" "numeric job ID"
      exit 1
    fi

    # save slurm.options after submission
    "$ODEV_PATH/src/slurm_options_write.sh" "$PROJECT_PATH" "$config" "$job_id" || {
      echo "${bold}Slurm job:${normal}" >&2
      printf 'Job ID:     %s\n' "$job_id" >&2
      exit 1
    }

    # print Slurm job information
    get_worker
    echo "${bold}Slurm job:${normal}"
    printf 'Job ID:     %s\n' "$job_id"
    printf 'Worker:     %s\n' "$worker"
    printf 'Submitted:  %s\n' "$(date -u '+%Y-%m-%d %H:%M:%S UTC')"
    echo ""

    # print slurm.options
    if [[ -f "$PROJECT_PATH/slurm.options" ]]; then
      echo "${bold}Slurm options:${normal}"
      cat "$PROJECT_PATH/slurm.options"
      echo ""
    fi

    # print configuration file
    echo "${bold}Configuration file:${normal}"
    cat "$config"
    echo ""

    exit 0
  fi
fi

# print configuration file
echo "${bold}Configuration file:${normal}"
cat "$config"
echo ""

exec .venv/bin/python main.py --config "$config"
