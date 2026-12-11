#!/usr/bin/env bash

# constants
INVENTORY_PATH="$("$ODEV_PATH/src/read_yml.py" --db "$ODEV_PATH/vars.yml" paths inventory)"

# helpers
lower() {
  printf '%s' "${1,,}"
}

CREATE_PYTHON_DESCRIPTION="Create a Python project using a hello-world matrix example"
CREATE_PYTHON_FLAGS=(
  "backend,b,Choose local or slurm,local|slurm,local"
  "project,p,Project name,-,-"
  "push,,Push to GitHub,0|1,1"
)
CREATE_PYTHON_FLAGS_MANDATORY="project,push"

BUILD_PYTHON_DESCRIPTION="Create a Python .venv from the project's requirements"
BUILD_PYTHON_FLAGS=(
  "project,p,Project name,-,-"
)
BUILD_PYTHON_FLAGS_MANDATORY="project"

DELETE_PYTHON_DESCRIPTION="Deletes a $(lower PYTHON) project"
DELETE_PYTHON_FLAGS=(
  "project,p,Project name,-,-"
)
DELETE_PYTHON_FLAGS_MANDATORY="project"

RUN_PYTHON_DESCRIPTION="Run a Python project using its .venv and selected configuration"
RUN_PYTHON_FLAGS=(
  "project,p,Project name,-,-"
  "numa,,Run through Slurm on the current machine's NUMA index,-,-"
  "config,c,Configuration index,-,-"
  "slurm,s,Choose srun or sbatch for execution on Slurm eligible workers,srun|sbatch,-"
)
RUN_PYTHON_FLAGS_MANDATORY="project,config"

VALIDATE_PYTHON_DESCRIPTION="Validate Python matrix multiplication in a .venv"
VALIDATE_PYTHON_FLAGS=(
)
VALIDATE_PYTHON_FLAGS_MANDATORY=""
