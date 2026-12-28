function [vals,warnings,conds,info] = evalKNN(F,v,varargin)
% evaluate one batch of centers with KNN neighborhoods
%
% The warning flags are returned to eval, which emits them once for all
% batches.

v = v(:);
N = numel(v);
warnings = initWarnings;

% a smooth support radius needs a buffer of candidates outside the support
nn = candidateCount(F);

[ind,dist] = F.nodes.find(v,nn,varargin{:});
if F.subsample
  ind = findOptimalSubset(F,ind,v,varargin{:});
  nn = F.dim;
  dist = reshape(angle(v.subSet(repelem((1:N).',nn,1)), ...
    F.nodes.subSet(reshape(ind.',[],1))),nn,N).';
end

% compact local weights
if F.use_smooth_delta
  deltas = F.supportMargin * get_option(varargin,'smoothDelta',[]);
  deltas = max(real(deltas(:)),realmin);

  % enlarge the radius only where fewer than dim rows would carry weight
  weights = F.w(dist ./ deltas);
  deltaFallback = sum(weights > 0,2) < F.dim;
  if any(deltaFallback)
    if F.subsample
      fallbackDelta = F.supportMargin * max(dist,[],2);
    else
      fallbackDelta = F.supportMargin * dist(:,F.dim);
    end
    deltas(deltaFallback) = max(deltas(deltaFallback),fallbackDelta(deltaFallback));
    weights(deltaFallback,:) = F.w(dist(deltaFallback,:) ./ deltas(deltaFallback));
  end

  positiveCount = sum(weights > 0,2);
  warnings.smoothTooFew = any(deltaFallback | positiveCount < F.dim);

  % only a candidate with a relevant weight can truncate the compact support
  candidateLimit = ~F.subsample & positiveCount == nn & ...
    min(weights,[],2) > F.candidateTol * max(weights,[],2);
  warnings.smoothAllCandidates = any(candidateLimit);
else
  deltas = max(real(F.supportMargin * max(dist,[],2)),realmin);
  weights = F.w(dist ./ deltas);
  deltaFallback = false(N,1);
  candidateLimit = false(N,1);
end

% Voronoi and outlier factors, ind has the N × nn layout of the weights
weights = weights .* F.vor_weights(ind);
if F.detectOutliers
  weights = weights .* exp(-F.outlierIndicators(ind));
end
weights = max(real(weights),0);

if nargout > 3
  [vals,conds,info] = evalLocal(F,v,ind,weights,varargin{:});
  info.deltaFallback = deltaFallback;
  info.candidateLimit = candidateLimit;
elseif nargout > 2
  [vals,conds] = evalLocal(F,v,ind,weights,varargin{:});
else
  vals = evalLocal(F,v,ind,weights,varargin{:});
end

end
