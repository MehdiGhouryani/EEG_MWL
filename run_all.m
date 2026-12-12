function run_all()
% Run the reproducible STEW pipeline (steps 1-9).
steps = {@step1_env_test, @step2_load_STEW, @step3_preprocess, ...
    @step4_features, @step5_classify, @step6_report, ...
    @step7_controls, @step8_confound, @step9_ica1hz};
for k = 1:numel(steps)
    steps{k}();
end
end
