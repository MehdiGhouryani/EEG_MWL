#!/usr/bin/env python3
"""Dependency-free repository contract checks; this does NOT execute MATLAB."""
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]

REQUIRED = [
    "README.md",
    "run_all.m",
    "step1_env_test.m",
    "step13_mvar_fit_validate.m",
    "step13a_mvar_oos_order_validation.m",
    "utils/mwl_mvar_oos_prepare.m",
    "utils/mwl_mvar_oos_score.m",
    "utils/mwl_mvar_spectral_radius.m",
    "utils/mwl_normalize_preproc_summary.m",
    "step14_dDTF_extract.m",
    "step15_connectivity_features.m",
    "step16_paper_classify.m",
    "utils/mwl_config.m",
    "utils/mwl_features.m",
    "utils/mwl_make_folds.m",
    "utils/mwl_aggregate_subject_accuracy.m",
    "docs/PROJECT_STATUS.md",
    "docs/PAPER_PROTOCOL_REPRODUCTION.md",
    "docs/SIFT_DDTF_IMPLEMENTATION_NOTES.md",
    "docs/RUN_GUIDE.md",
]

def fail(message: str) -> None:
    print(f"FAIL: {message}")
    raise SystemExit(1)

def read(path: str) -> str:
    file = ROOT / path
    if not file.is_file():
        fail(f"required file missing: {path}")
    return file.read_text(encoding="utf-8")

for path in REQUIRED:
    read(path)

# The 6 s / 4 s sliding-window schedule must produce exactly 37 windows.
cfg = read("utils/mwl_config.m")
def numeric(pattern: str, default=None):
    match = re.search(pattern, cfg)
    return float(match.group(1)) if match else default

fs = numeric(r"cfg\.fs\s*=\s*(\d+)")
duration = numeric(r"cfg\.nSamples\s*=\s*(\d+)\s*\*\s*cfg\.fs")
window = numeric(r"cfg\.siftWindowLengthSec\s*=\s*([\d.]+)")
step = numeric(r"cfg\.siftWindowStepSec\s*=\s*([\d.]+)")
channels = len(re.findall(r"'(?:AF3|F7|F3|FC5|T7|P7|O1|O2|P8|T8|FC6|F4|F8|AF4)'", cfg))
if (fs, duration, window, step, channels) != (128.0, 150.0, 6.0, 4.0, 14):
    fail(f"unexpected EEG/SIFT config: fs={fs}, duration={duration}, window={window}, step={step}, channels={channels}")
n_samples = int(fs * duration)
win_samples = int(fs * window)
step_samples = int(fs * step)
n_windows = len(range(0, n_samples - win_samples + 1, step_samples))
if n_windows != 37:
    fail(f"expected 37 sliding windows, got {n_windows}")
for token in ["cfg.siftAlgorithm", "MWL_SIFT_ALGORITHM", "MWL_SIFT_MORDER_MAX", "MWL_SIFT_SUBJECTS", "cfg.siftDetrendMethod", "cfg.siftNormalizeMethods", "cfg.siftDowndate", "cfg.siftAbsvalsq"]:
    if token not in cfg:
        fail(f"SIFT cache identity/config missing {token}")

# SIFT validation fields must match the actual SIFT output structures.
step13 = read("step13_mvar_fit_validate.m")
for token in [
    "est_dispMVARParamCheck",
    "V.PCstats.PC",
    "V.stabilitystats.stability",
    "V.whitestats",
    "effectiveRank",
    "parameterRatio",
    "step13:unstableModel",
    "step13:underdeterminedMVAR",
    "step13:orderRangeUnderdetermined",
    "step13:subsetRecordings",
    "step13:recordingMetadata",
    "expectedSubjectCount",
    "C.mwlSiftInfo.fileName",
    "regularizationInfo",
    "EEG.CAT.MODEL.lambda",
    "EEG.CAT.MODEL.rho",
    "EEG.CAT.MODEL.alpha",
    "SIFT internal per-window heuristic: 0.1 * lambda_max",
    'M.Label ~= double(string(M.Condition) == "hi")',
    "SMOKE MODE",
    "maxOrderRatio",
    "mvar_glADMM",
    "orderCriterionInterpretation",
    "dense M^2*p AIC penalty is not adjusted for Group Lasso effective degrees of freedom",
    "Treat this order selection as exploratory until out-of-sample order",
]:
    if token not in step13:
        fail(f"Step13 missing required diagnostic contract: {token}")

# Preprocessing summary producer/consumer schema contract.
step3 = read("step3_preprocess.m")
for token in ["Condition = string(M.Condition(okIdx))", "table(Subject, Condition, Label, FileName"]:
    if token not in step3:
        fail(f"Step3 preprocessing summary must emit canonical Condition: {token}")
schema = read("utils/mwl_normalize_preproc_summary.m")
for token in ["'Cond'", "'Condition'", "ambiguousCondition", "'Subject','Condition','Label','FileName'"]:
    if token not in schema:
        fail(f"Preprocessing summary schema normalizer missing: {token}")
for path in ["step13_mvar_fit_validate.m", "step13a_mvar_oos_order_validation.m"]:
    if "mwl_normalize_preproc_summary" not in read(path):
        fail(f"{path} must normalize legacy preprocessing summary schemas")
if "preproc_summary_schema" not in read("step1_env_test.m"):
    fail("Step1 must regression-test legacy preprocessing summary schema handling")

# Leakage-safe pilot MVAR order validation contract.
step13a = read("step13a_mvar_oos_order_validation.m")
for token in [
    "mvar_glADMM",
    "candidateOrders = cfg.siftMorderRange(1):cfg.siftMorderRange(2)",
    "trainFraction = 0.80",
    "nSelectedWindows = 9",
    "mwl_mvar_oos_prepare",
    "mwl_mvar_oos_score",
    "mwl_mvar_admm_lambda",
    "lambdaMax",
    "admm_gl",
    "ADMMConverged",
    "PrimalResidual",
    "DualResidual",
    "MeanADMMIterations",
    "MaxADMMIterations",
    "findgroups( ...\n    T.Subject",
    "'VariableNames',{'Subject','ModelOrder'",
    "PreprocCacheDatenum",
    "SiftConfigTag",
    "preprocSource.datenum",
    "NumAttempts",
    "SolverAttempted",
    "NumSolverAttempts",
    "TrainRegressionTimePoints",
    "TrainRegressionTimePoints(row) = nTrain-p",
    "TrainParameterToTimeSampleRatio",
    "cfg.nChannels^2*p/(nTrain-p)",
    "MeanTrainParameterToTimeSampleRatio",
    "NumConverged",
    "NumStable",
    "NumWindowFits",
    "NumUnstable",
    "NumFailed",
    "ConvergenceRate",
    "StabilityRate",
    "ScoreRate",
    "step13a:noValidFits",
    "prepError",
    "pilotConfigToken",
    "mwl_mvar_spectral_radius",
    "SpectralRadius",
    "Stable",
    "Rho(row)",
    "Alpha(row)",
    "MaxIterations(row)",
    "designMatrixBlockSize",
    "exactly two subjects",
    "numel(unique(M.Subject))",
    "numel(unique(string(M.FileName)))",
    "algorithmConfig",
    "orderConfig",
    "windowSpacing",
]:
    if token not in step13a:
        fail(f"Step13a missing OOS validation contract: {token}")
# Candidate orders must include every integer in the configured inclusive range.
if "candidateOrders = cfg.siftMorderRange(1):cfg.siftMorderRange(2)" not in step13a:
    fail("Step13a must expand the full inclusive MVAR order range")
if "numel(candidateOrders)" not in step13a:
    fail("Step13a output row count must scale with all candidate orders")

# Verify the documented dense VAR parameter/time-sample ratios.
train_samples = int(0.80 * win_samples)
expected_ratios = [channels**2 * p / (train_samples - p) for p in (1, 2, 3)]
expected_values = [0.320, 0.641, 0.962]
if any(abs(actual - expected) > 0.001 for actual, expected in zip(expected_ratios, expected_values)):
    fail(f"unexpected MVAR pilot train parameter ratios: {expected_ratios}")

prepare = read("utils/mwl_mvar_oos_prepare.m")
for token in ["trainMean = mean(trainRaw,2)", "trainScale = std(trainRaw,0,2)", "designTrain \\ trainZ'", "testZ"]:
    if token not in prepare:
        fail(f"OOS preprocessing missing train-only transform: {token}")
stability = read("utils/mwl_mvar_spectral_radius.m")
for token in ["companion(1:nChannels,:)", "eig(companion)", "radius < 1"]:
    if token not in stability:
        fail(f"VAR stability helper missing companion-matrix contract: {token}")
score = read("utils/mwl_mvar_oos_score.m")
for token in ["one-step-ahead", "coefficientBlock", "testNRMSE", "baselineNRMSE"]:
    if token not in score:
        fail(f"OOS score helper missing prediction contract: {token}")
mvar_test = read("step1_env_test.m")
for token in ["mvar_oos_helpers", "OOS preprocessing used held-out samples", "A1multi", "A2multi", "AR2", "score2Transposed", "score2Swapped"]:
    if token not in mvar_test:
        fail(f"Step1 MVAR regression controls missing: {token}")

# dDTF output contract and explicit squared-modulus convention.
step14 = read("step14_dDTF_extract.m")
for token in [
    "'absvalsq', cfg.siftAbsvalsq",
    "EEG.CAT.Conn.(cfg.siftDdtfMethod)",
    "isreal(dDTF)",
    "numel(cfg.siftFreqs)",
    "sourceSiftDatenum",
    "C.mwlDdtfInfo.fileName",
    "C.mwlDdtfInfo.condition",
    "S.mwlSiftInfo.fileName",
    "S.mwlSiftInfo.condition",
]:
    if token not in step14:
        fail(f"Step14 missing required dDTF contract: {token}")

# Step15 producer and Step16 consumer must agree on saved feature names.
features = read("utils/mwl_features.m")
for token in ["edge(2) == cfg.bandEdgesHz(end,2)", "fr <= edge(2)"]:
    if token not in features:
        fail(f"PSD band edge handling missing: {token}")
if "Gamma PSD feature must include the 45 Hz upper boundary" not in read("step1_env_test.m"):
    fail("Step1 must regression-test the inclusive 45 Hz gamma PSD boundary")

step15 = read("step15_connectivity_features.m")
step16 = read("step16_paper_classify.m")
for token in ["'Xconn'", "'Xstat'", "'windowMeta'", "'edgeMap'", "directionConvention", "mwlDdtfInfo", "mwlConnectivityInfo.subject", "mwlConnectivityInfo.label", "C.mwlConnectivityInfo.condition", "D.mwlDdtfInfo.condition"]:
    if token not in step15:
        fail(f"Step15 does not persist {token}")
for token in ["'Xconn','Xstat','windowMeta','edgeMap'"]:
    if token not in step16:
        fail(f"Step16 does not consume the Step15 cache contract: {token}")

# Ensure fold-local 7-fold LDA/AUC and recording aggregation are present.
for token in [
    "subject_grouped_7fold",
    "recording_grouped_7fold",
    "window_7fold",
    "select_top_edges",
    "innerFolds",
    "foldAuc",
    "rank_auc",
    "univariate LDA",
    "aggregate_recordings",
    "mwl_aggregate_subject_accuracy",
    "SubjectAccuracyMean",
    "windowAlignment",
    "step16:smokeSubset",
    "step16:conditions",
    "edgeMapSchema",
    "edgeMapOrder",
    "expectedColumn",
    "windowMeta.Condition",
    "RecordingAccuracy",
]:
    if token not in step16:
        fail(f"Step16 missing evaluation contract: {token}")

# Protect caller environment and keep classifier smoke data balanced.
selftest = read("run_selftest.m")
if "previousDataset = getenv('MWL_DATASET')" not in selftest or "onCleanup" not in selftest:
    fail("run_selftest must restore the caller's MWL_DATASET value")
step5 = read("step5_classify.m")
if "rng(cfg.seed + 10000*r + 1000*k + 100*s + m" not in step5:
    fail("Step5 classifier fits must use paired deterministic seeds")
train_predict = read("utils/mwl_train_predict.m")
for token in ["Non-finite values", "Training labels must contain both classes", "All training features are constant"]:
    if token not in train_predict:
        fail(f"Classifier helper missing input validation: {token}")
step11 = read("step11_blinkfree.m")
if "features_on_kept_segments" not in step11 or "minSegmentSec" not in step11:
    fail("Step11 must compute features within contiguous clean segments")
if "rng(cfg.seed + 10000*r + 1000*k + 100*s + m" not in step11:
    fail("Step11 A/B classifier fits must use paired deterministic seeds")
subject_metrics = read("utils/mwl_aggregate_subject_accuracy.m")
for token in ["recordCorrect", "subjectAccuracy", "unique(recordId,'stable')"]:
    if token not in subject_metrics:
        fail(f"Subject metric helper missing aggregation contract: {token}")
if "t_subject_metrics" not in read("step1_env_test.m"):
    fail("Step1 must regression-test subject-level metric aggregation")
folds = read("utils/mwl_make_folds.m")
for token in ["mwl:folds:subjects", "mwl:folds:counts", "mwl:folds:groups"]:
    if token not in folds:
        fail(f"Subject fold helper missing input validation: {token}")
if "t_group_folds" not in read("step1_env_test.m"):
    fail("Step1 must regression-test deterministic subject-grouped folds")
envtest = read("step1_env_test.m")
if "tr = [1:25 31:55]" not in envtest or "te = [26:30 56:60]" not in envtest:
    fail("classifier environment smoke test must include both classes in train and test")

# Catch stale instructions that previously referred to a deleted test or
# claimed that the current repository had no dDTF implementation.
docs = [*ROOT.glob('*.md'), *(ROOT / 'docs').rglob('*.md'),
        ROOT / 'data/STEW/README.md', ROOT / 'eeglab/README.md']
markdown = "\n".join(p.read_text(encoding='utf-8') for p in docs if p.is_file())
for p in docs:
    if not p.is_file():
        continue
    for link in re.findall(r'\]\(([^\s)]+)\)', p.read_text(encoding='utf-8')):
        if '://' in link or link.startswith(('#','mailto:')):
            continue
        target = link.split('#',1)[0]
        if target and not (p.parent / target).exists():
            fail(f'broken relative link: {p.relative_to(ROOT)} -> {link}')

if "test_window_segmentation" in markdown:
    fail("documentation references removed test_window_segmentation.m")
if "نسخه‌ی فعلی dDTF/SIFT را پیاده‌سازی نکرده است" in markdown:
    fail("documentation contains stale claim that current dDTF/SIFT code is absent")

print("PASS: repository contract checks")
print(f"PASS: {n_windows} windows ({window:g}s / {step:g}s), {channels} channels, {fs:g} Hz")
print("NOTE: static checks only; MATLAB/EEGLAB/SIFT runtime is not tested here.")
