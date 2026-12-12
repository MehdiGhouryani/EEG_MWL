# Static audit of v7 source migration

Date: 2026-12-12

## File inventory
- Source archive contains 35 MATLAB files.
- Repository contains 18 root-level MATLAB files and 17 shared functions in `utils/`.
- All 11 pipeline/diagnostic steps are present.
- `run_all.m` calls steps 1–9; steps 10–11 are run separately by the harness.

## Dependency scan
A static scan of the 35-file source package found 17 distinct `mwl_*` helper references. All 17 have matching function definitions in the package:
`mwl_config`, `mwl_err_where`, `mwl_feature_names`, `mwl_features`, `mwl_filter_copy`, `mwl_holm`, `mwl_ica_fit`, `mwl_log`, `mwl_make_eeg`, `mwl_make_folds`, `mwl_preprocess`, `mwl_quiet`, `mwl_require_file`, `mwl_set_chanlocs`, `mwl_subject_acc`, `mwl_train_predict`, `mwl_write_lines`.

## Hardening applied during migration
- `step3_preprocess` now checks that cached MAT files contain `dataA`, `dataB`, and `info`; validates matrix dimensions/channel count; and checks consistency between `info.samples` and cached matrix length before accepting a cache.
- The cache metadata check uses `whos('-file',...)` to avoid loading full EEG matrices solely to validate cache structure.

## Not verified in this environment
- MATLAB syntax/runtime execution.
- EEGLAB, ICLabel, DIPFIT, CleanLine, ASR or SIFT integration.
- `step1_env_test`, `run_selftest`, `smoke_test_v7`.
- Reproduction of the archived Accuracy numbers.

The local execution environment has neither MATLAB nor Octave installed. Static dependency completeness is not a substitute for MATLAB runtime validation.


## Step12 protocol sensitivity (new, not part of v7)
- Added `step12_protocol_sensitivity.m` to compare recording-level 70/30 holdout, subject-level 70/30 holdout, random recording-level 7-fold, and subject-grouped 7-fold.
- Targets are gamma+NN (approximate current analogue of the paper's Statistical+PSD/Gamma/NN) and all+SVM (current strongest baseline).
- Split seeds are reset so A/B use paired splits.
- This script is intentionally not included in `run_all.m`; it is optional and has not been run in MATLAB.


## SIFT design correction
- The NCIM paper's 6s window and 4s step describe the sliding-window MVAR fit in SIFT, which produces the reported 37 dDTF matrices from a 150-second recording.
- A separate manual segmentation stage was deliberately removed to avoid double-windowing before SIFT.
- Steps13–16 now implement direct SIFT MVAR fit/validation, dDTF extraction, matched-window Statistical+PSD/Connectivity features, and fold-local Top-30 classification. They are present but not runtime-tested. Step16 uses empirical univariate rank-AUC as a leakage-safe approximation; the paper's full 7-fold LDA-based edge scoring remains a replication detail to validate.
