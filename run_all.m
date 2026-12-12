function run_all()
% Run the full pipeline in order. Every step can also be run on its own.
setup_project(false);
steps = {@step1_env_test, @step2_load_STEW, @step3_preprocess, ...
         @step4_features, @step5_classify, @step6_report, @step7_controls, @step8_confound, @step9_ica1hz};
for i = 1:numel(steps)
    t0 = tic;
    steps{i}();
    fprintf('[run_all] %s finished in %.1f min\n', func2str(steps{i}), toc(t0) / 60);
end
end
