# STEW dataset

Place the 96 raw recordings here:
- `sub01_lo.txt` ... `sub48_lo.txt`
- `sub01_hi.txt` ... `sub48_hi.txt`

Each file is expected to contain 19,200 rows × 14 columns (128 Hz, 150 s). Raw data are intentionally excluded from Git. Use `prepare_data(zipPath)` from the project root to extract the downloaded STEW archive into this folder.

Dataset source: https://ieee-dataport.org/open-access/stew-simultaneous-task-eeg-workload-dataset
