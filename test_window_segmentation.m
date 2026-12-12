function test_window_segmentation()
% Dependency-free test for the NCIM paper's 6 s / 4 s segmentation.
fs = 128;
nSamples = 150 * fs;
X = reshape(single(1:(14 * nSamples)), 14, nSamples);
[W, starts] = mwl_segment_windows(X, fs, 6, 4);
assert(isequal(size(W), [14, 6 * fs, 37]), 'Expected 14 x 768 x 37 windows.');
assert(isequal(starts, 1:4 * fs:(nSamples - 6 * fs + 1)), 'Unexpected window starts.');
assert(isequal(W(:, :, 1), X(:, 1:6 * fs)), 'First window mismatch.');
lastStart = starts(end);
assert(isequal(W(:, :, end), X(:, lastStart:(lastStart + 6 * fs - 1))), 'Last window mismatch.');
fprintf('WINDOW SEGMENTATION TEST PASSED: %d windows, %d samples/window, %d-sample step.\n', ...
    size(W, 3), size(W, 2), 4 * fs);
end
