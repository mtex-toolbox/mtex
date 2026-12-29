function out = calcGBVotes(job,varargin)
% compute votes from grain boundaries
%
% Syntax
%
%   % compute votes from all p2c and c2c boundaries
%   job.calcGBVotes('threshold', 2*degree)
%
%   % compute votes only from p2c boundaries -> growth algorithm
%   job.calcGBVotes('p2c', 'threshold', 3*degree, 'tol', 1.5*degree)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.votes - table of votes
%
% Options
%  p2c  - consider only parent / child grain boundaries
%  c2c  - consider only child / child grain boundaries
%  bestFit   - best fitting parent wins
%  threshold - threshold fitting angle between job.p2c and the boundary OR
%  tolerance - range over which the probability increases from 0 to 1 (default 1.5)
%  numFit    - number of fits to be computed
%  reconsiderAll - reconsider also already reconstructed grains, minimising the
%    boundary length of disagreeing neighbours
%

numFit = get_option(varargin,'numFit',2);
noOpt = ~check_option(varargin,{'p2c','c2c'});

% maybe we should consider only some of the grains
if nargin > 1 && isnumeric(varargin{1})

  id = varargin{1};
  wasChild = true(size(id));
  
else
  
  id = job.grains.id;
  
  % only the prior child grains needs to be considered
  wasChild = job.grainsPrior.phaseId==job.childPhaseId;

end

% if we reconsider all grains we need a separate algorithm
if check_option(varargin,'reconsiderAll')

  % all variants of the original child orientations
  r = job.grains.id2ind(id(wasChild));
  oriV = variants(job.p2c, job.grainsPrior('id',id(wasChild)).meanOrientation);
  numV = size(oriV,2);

  % current parent orientations, NaN for child grains
  oriG = repmat(orientation.nan(job.csParent),length(job.grains),1);
  oriG(job.isParent) = job.grains(job.isParent).meanOrientation;

  % the variant closest to the current orientation, 0 for child grains
  lab = zeros(size(r)); d = inf(size(r));
  for iV = 1:numV
    a = angle(oriV(:,iV),oriG(r)); lab(a<d) = iV; d = min(d,a);
  end

  % directed neighbour pairs k -> n with their common boundary length L
  gB = job.grains.boundary;
  isIn = all(gB.grainId,2) & gB.grainId(:,1) ~= gB.grainId(:,2);
  [pairs,~,j] = unique(sort(gB.grainId(isIn,:),2),'rows');
  L = accumarray(j,gB.segLength(isIn));
  if check_option(varargin,'curvatureFactor')
    L = L .* calcBndWeights(gB,pairs,varargin{:});
  end
  pairs = [pairs; fliplr(pairs)]; L = [L;L];
  [isR,k] = ismember(pairs(:,1),id(wasChild));
  k = k(isR); L = L(isR); n = job.grains.id2ind(pairs(isR,2));
  [~,kN] = ismember(n,r);
  M = sparse(k,1:numel(k),L,numel(r),numel(k));

  thr = get_option(varargin,'threshold',2*degree);
  tol = get_option(varargin,{'tol','tolerance'},thr);

  % minimise sum L * (1 - prob) by moving non-neighbouring grains to their best variant
  fit = nan(numel(k),numV); upd = true(size(k));
  while true

    for iV = 1:numV
      fit(upd,iV) = angle(oriV(k(upd),iV), oriG(n(upd)));
    end
    if check_option(varargin,'bestFit'), break; end
    prob = 1 - 0.5 * (1 + erf(2*(fit - thr)./tol));
    prob(~(prob >= 1e-2)) = 0;

    % S(k,v) - boundary length agreeing with variant v of grain k
    S = full(M * prob);
    [best,newLab] = max(S,[],2);
    gain = best - S((max(lab,1)-1)*numel(r) + (1:numel(r)).') .* (lab>0);

    % a grain moves only if it gains more than every gaining neighbour
    move = gain > 1e-9;
    gN = [0; gain .* move]; gN = gN(kN+1);
    move(k(gN > gain(k) | (gN == gain(k) & kN < k))) = false;
    if ~any(move), break; end

    lab(move) = newLab(move);
    oriG(r(move)) = oriV((newLab(move)-1)*numel(r) + find(move));
    upd = kN > 0; upd(upd) = move(kN(upd));

  end

  if check_option(varargin,'bestFit')
    wC = find(wasChild);
    votes = accumVotes(repmat(wC(k),1,numV), repmat(1:numV,numel(k),1), fit,...
      length(id), varargin{:},'numFit',numV);
  else
    % the chosen variant first, probability the agreeing share of the boundary
    key = S; key((lab(lab>0)-1)*numel(r) + find(lab)) = inf;
    [~,pId] = sort(key,2,'descend');
    S = S ./ max(full(sum(M,2)),eps);
    votes = table(zeros(length(id),numV),zeros(length(id),numV),'VariableNames',{'parentId','prob'});
    votes.parentId(wasChild,:) = pId;
    votes.prob(wasChild,:) = S((pId-1)*numel(r) + (1:numel(r)).');
  end
  
else
  
  % parent-child - votes
  if ~isempty(job.parentGrains) && (noOpt || check_option(varargin,'p2c'))
  
    % extract parent to child grain pairs with the corresponding orientations
    % averaged along the boundary
    [grainPairs, oriParent, oriChild] = getP2CPairs(job,varargin{:});
    grainId1 = repmat(grainPairs(:,2),1,numFit);

    % compute for each parent/child pair of grains the best fitting parentId
    [parentId1, fit1] = calcParent(oriChild,oriParent,job.p2c,'numFit',numFit,'id');

  else
    parentId1 = [];
    fit1 = [];
    grainId1 = [];
  end

  % child-child - votes
  if noOpt || check_option(varargin,'c2c')

    % extract child to child grain pairs with the corresponding orientations
    % averaged along the boundary
    [grainId2, oriChild, w2] = getC2CPairs(job,'minDelta',2*degree,varargin{:});
    
    % compute for each parent/child pair of grains the best fitting parentId
    [parentId2, fit2] = calcParent(oriChild,job.p2c,'numFit',numFit,'id');
    grainId2 = repmat(grainId2,1,1,numFit);
    w2 = repmat(w2,1,1,numFit);
    fit2 = repmat(reshape(fit2,[],1,numFit),1,2,1);
    
    % TODO: the curvature weight is currently not considered!!


  else
    parentId2 = [];
    fit2 = [];
    grainId2 = [];
  end

  % turn grainId into grainInd
  grainInd = job.grains.id2ind([grainId1(:);grainId2(:)]);

  % accumulate votes, i.e. compute a probability for each grain / parentId
  % combination
  votes = accumVotes(grainInd, [parentId1(:);parentId2(:)], ...
    [fit1(:); fit2(:)], length(job.grains), varargin{:});

end

% output
if nargin > 1 && isnumeric(varargin{1})
  out = votes;
else
  job.votes = votes;  
  out = job;
end