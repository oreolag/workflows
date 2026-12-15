<p align="right">
<a href="https://github.com/oreolag/cli/tree/main">CLI</a>
</p>

<h1 align="center">
  Workflows
</h1>

<!-- docs:workflows_readme_intro:start -->
```workflows``` is the community workflow repository for [Oreol CLI](https://github.com/oreolag/cli/tree/main)-based clusters. Each workflow provides reproducible, ready-to-use environments and execution pipelines for popular HPC, ML, and AI frameworks, enabling researchers and engineers to easily deploy and run accelerated applications on heterogeneous on-premises hardware.

Using ```odev``` GitHub integration, users can easily share workflows with the community and contribute to an open ecosystem of reusable software for modern accelerated computing platforms.
<!-- docs:workflows_readme_intro:end -->

<!-- docs:workflows_readme_first_workflow:start -->
## Creating Your First Workflow

Create a workflow to bring together the steps your application needs, such as creating a project, building code, programming devices, and running or validating results.

```bash
odev create workflow --name my_first_workflow
```

On first use, `odev` asks permission to fork `oreolag/workflows` into your GitHub account, or reuses your existing fork. If you haven’t authenticated with GitHub CLI, run `gh auth login` first.

Create a project using your new workflow:

```bash
odev create my_first_workflow --name my_first_project
```

Then run it with:

```bash
odev run my_first_workflow --name my_first_project
```

The generated workflow provides a starting template that you can customize with your application’s commands.
<!-- docs:workflows_readme_first_workflow:end -->

## Python workflow

The Python workflow starts with an editable `main.py` matrix example. Other
Python modules can be imported from this entry point.

```bash
odev create python --project example --push 0
odev create config --workflow python --project example
odev build python --project example
odev run python --project example --config 1
```

`--project`/`-p` selects the project for create, build, run and delete. `--push`
is long-only. Build prepares `.venv` from `requirements.txt`; it does not compile
the Python program. The root `config_spec.json` defines the questions, and
numbered experiment values are generated under `configs/`.

Every Python project includes `main.sbatch` and a project-local `slurm.options`;
there is no creation-time backend selection. Experiment JSON contains only
application parameters. Choose Slurm when running:

```bash
odev run python --project example --config 1 --slurm srun
odev run python --project example --config 1 --slurm sbatch
```

`python/run.sh` sources CLI's `slurm_options_read.sh` and calls Slurm directly.
The options file supplies resource requests for both modes; it is read as data.
The workflow controls job name (`python/<project>`), working directory and logs.
Batch submission creates `logs/` on first use and writes
`main.config_001-<job-id>.out` and `main.config_001-<job-id>.err` for
`configs/config_001.json`. The submitted resource options are captured in
`main.config_001-<job-id>.opt`. The prefix follows the selected config filename.
Local and foreground output
remain in the terminal. `main.sbatch` has no resource directives; its `srun`
launches the application within the batch allocation.

The program, configuration and prepared environment must be accessible at the
same path on the execution workers. Slurm and shared MUNGE authentication must
already be configured. The workflow checks CMDB controller assignment before
Slurm execution; Booking enforcement remains pending. Multiple tasks run
independent copies of the example. NumPy thread policy is in the template's
`main.py`, where it reads Slurm's CPU allocation before importing NumPy.

Run checks the build and presence of generated configurations before prompting
for a configuration index. `--numa` is mutually exclusive with `--slurm` and
currently only prints “To be implemented”; it does not execute or submit a job.

Project names, configuration indices, Slurm modes and CMDB NUMA indices support
completion. See the [Python template documentation](https://github.com/oreolag/cli/blob/main/templates/python/README.md)
for application parameters, resource options and log paths.
