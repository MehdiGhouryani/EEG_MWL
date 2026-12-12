# CHANGELOG

## v7 source migration
- Transfer of all MATLAB pipeline steps 1–11 and shared utility functions from `EEG_MWL_Project_v7.zip`.
- `run_all.m` executes steps 1–9; steps 10 and 11 are optional diagnostics.
- `harness_run_v6.m` and `harness_summarize_v6.m` are included for diagnostic execution and reporting.
- Reference v7 code is imported without intentional scientific-method changes. Future fixes should be isolated in separate commits.

## v7 original notes
- Shared helpers: mwl_make_folds, mwl_subject_acc, mwl_holm, mwl_write_lines, mwl_make_eeg, mwl_filter_copy, mwl_ica_fit.
- Logger records configuration in each log.
- Step 9 fits ICA on a high-passed copy (default 1 Hz) and applies the unmixing to 0.5–45 Hz data.

## Next
- Add paper-compatible Statistical + PSD feature sets and dDTF/SIFT.
- Keep paper-style and subject-independent evaluation as separate tracks.
- Add nested feature/model selection and reproducible experiment metadata.
