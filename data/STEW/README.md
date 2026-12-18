# STEW

Place **one ZIP** from [IEEE DataPort](https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset) in this folder. Run `run_all` from the repository root. No renaming is needed.

Alternatively place all 96 files in `STEW Dataset/` or directly here. Use only one of these locations. Each subject (01–48) needs both `sub01_lo.txt` and `sub01_hi.txt` with the corresponding number. Each recording has 19,200 rows and 14 columns. Ratings are optional.

Existing raw files take precedence. To replace them explicitly from the ZIP, run `prepare_data`. Only this README is tracked in this directory.
