# EEGLAB

When EEGLAB is absent, `run_all` uses Git to install EEGLAB and its recursive submodules in `local/` on first use. The pinned revision matches the default CI dependency.

For offline use, copy a complete installation under this folder before running MATLAB. Include ICLabel with its dependencies, DIPFIT, FIRfilt and sample_data. An installation already on the MATLAB path takes precedence. Avoid adding all subfolders with genpath.

SIFT 1.6 is only needed for the separate connectivity workflow. See [run guide](../docs/RUN_GUIDE.md).
