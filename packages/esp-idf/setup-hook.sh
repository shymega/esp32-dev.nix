# Set up the environment `export.sh` would, without a venv or downloaded tools.
# Toolchains are not part of esp-idf: add them to the devShell alongside it.
export IDF_PATH=@out@
export IDF_PYTHON_ENV_PATH=@pythonEnv@
# The constraints file is downloaded by `install.sh`; Python package versions
# are pinned by the Nix package instead.
export IDF_PYTHON_CHECK_CONSTRAINTS=${IDF_PYTHON_CHECK_CONSTRAINTS:-no}
