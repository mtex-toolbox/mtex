function [vals,warnings,conds,info] = evalRange(F,v,varargin)
% evaluate one batch of centers with fixed-radius neighborhoods
%
% Neighborhoods with too few or too many nodes are evaluated by KNN
% instead. The warning flags are returned to eval, which emits them once
% for all batches.

v = v(:);
N0 = numel(v);
numf = numel(F);
wantInfo = nargout > 3;
warnings = initWarnings;

vals = zeros(N0,numf);
conds = zeros(N0,1);
if wantInfo, info = initRegInfo(N0); end

[ind,dist] = F.nodes.find(v,F.delta);
nn = full(sum(ind,2));

% too few nodes would interpolate, with an unbounded expected Lebesgue
% constant, too many exceed oF_max - both get a KNN neighborhood instead
tooFew = nn <= F.dim;
tooMany = nn > F.dim * F.oF_max;
warnings.rangeTooFew = any(tooFew);
warnings.rangeTooMany = any(tooMany);
if any(tooFew | tooMany) && F.use_smooth_delta && isempty(F.auxgrid)
  F = F.init_auxgrid;
end

fallback = {tooFew,1; tooMany,F.oF_max};
for k = 1:2
  id = fallback{k,1};
  if ~any(id), continue; end

  % assigning oF also resets oF_max
  FK = F;
  FK.delta = 0;
  FK.oF = fallback{k,2};
  [valsK,condsK,infoK,warningsK] = FK.eval(v.subSet(id),varargin{:});

  warnings = mergeWarnings(warnings,warningsK);
  vals(id,:) = reshape(valsK,nnz(id),numf);
  conds(id) = condsK;
  if wantInfo, info = insertRegInfo(info,id,infoK); end
end
if all(tooFew | tooMany), return; end

% the neighborhoods of moderate size
J = find(~(tooFew | tooMany));
v = v.subSet(J);
ind = ind(J,:);
dist = dist(J,:);

if F.subsample
  ind = findOptimalSubset(F,ind,v,varargin{:});
end

[gridId,centerId] = find(ind.');
nn = full(sum(ind,2));

if F.subsample
  dist = angle(v.subSet(centerId),F.nodes.subSet(gridId));
else
  dist = dist.';
  dist = dist(ind.');
end

% compact local weights with Voronoi and outlier factors
w = F.w(reshape(full(dist),[],1) ./ F.delta);
w = w .* F.vor_weights(gridId);
if F.detectOutliers
  w = w .* exp(-F.outlierIndicators(gridId));
end

% the neighbors of every center in one row, filled up with weight zero
column = (1:numel(gridId)).' - repelem(cumsum(nn) - nn,nn);
at = sub2ind([numel(J) max(nn)],centerId,column);
ind = ones(numel(J),max(nn));
weights = zeros(numel(J),max(nn));
ind(at) = gridId;
weights(at) = max(real(w),0);

if wantInfo
  [vals(J,:),conds(J),infoJ] = evalLocal(F,v,ind,weights,varargin{:});
  info = insertRegInfo(info,J,infoJ);
elseif nargout > 2
  [vals(J,:),conds(J)] = evalLocal(F,v,ind,weights,varargin{:});
else
  vals(J,:) = evalLocal(F,v,ind,weights,varargin{:});
end

end
