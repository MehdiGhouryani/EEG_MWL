function radius = mwl_mvar_spectral_radius(AR)
% Spectral radius of the VAR companion matrix; stable iff radius < 1.
if ~isnumeric(AR) || ~isreal(AR) || ~ismatrix(AR) || ...
        isempty(AR) || any(~isfinite(AR(:))) || size(AR,1) < 1
    error('mwl:mvar:stabilityInput','AR must be a finite real coefficient matrix.');
end
nChannels = size(AR,1);
if mod(size(AR,2),nChannels) ~= 0
    error('mwl:mvar:stabilityShape','AR columns must be an integer multiple of channel count.');
end
modelOrder = size(AR,2)/nChannels;
companion = zeros(nChannels*modelOrder);
companion(1:nChannels,:) = double(AR);
if modelOrder > 1
    companion(nChannels+1:end,1:nChannels*(modelOrder-1)) = ...
        eye(nChannels*(modelOrder-1));
end
roots = eig(companion);
radius = max(abs(roots));
if ~isfinite(radius)
    error('mwl:mvar:stabilityResult','VAR companion matrix produced a non-finite spectral radius.');
end
end
