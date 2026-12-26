function job = calcParent2Child(job, varargin)
% compute optimal parent to child orientation relationship
%
% The function |calcParent2Child| uses the parent to child orientation
% relationship stored in |job.p2c| as a starting point for an iterative
% process to find a parent to child orientation
% relationship that best possible fits to the child to child
% misorientations in the measured grain data |job.grains|.
%
% Once child grains have been transformed to parent grains, the orientation relationship is
% refitted to them: to the misorientations between the child grains and the mean parent
% orientation of the parent grain around them, in turn with these means. Only certain child grains
% enter, those that fit no neighbouring parent grain, as a twin, about as well. With fewer than
% minCertain of them |job.p2c| remains as it is. Repeat the reconstruction with the new orientation
% relationship after <parentGrainReconstructor.revert.html |job.revert|>.
%
% Syntax
%
%   % find optimal parent to child orientation relationship
%   job.calcParent2Child
%
%   % refit it to a reconstruction
%   job.calcParentFromEnergy('twin',CSL(3,job.csParent),'noPixel')
%   job.calcParent2Child
%
%   % display distribtion of the misfit
%   histogram(job.calcGBFit ./ degree)
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.p2c - fitted parent to child orientation relationship
%
% Options
%  c2c - consider only child to child misorientations
%  p2c - consider only parent to child misorientations
%  peakFitting - use peak fitting algorithm
%  quantile  - consider only misorientation within this quantile to the current p2c guess (default 0.5)
%  threshold - only consider misorientations that are within this threshold of the current parent to child OR guess
%  minCertain - child grains needed to refit to a reconstruction (default 100)
%
% References
%
% * Tuomo Nyyssönen, <https://www.researchgate.net/deref/http%3A%2F%2Fdx.doi.org%2F10.1007%2Fs11661-018-4904-9?_sg%5B0%5D=gRJGzFvY4PyFk-FFoOIj2jDqqumCsy3e8TU6qDnJoVtZaeUoXjzpsGmpe3TDKsNukQYQX9AtKGniFzbdpymYvzYwhg.5jfOl5Ohgg7pW_6yACRXN3QiR-oTn8UsxZjTbJoS_XqwSaaB7r8NgifJyjSES2iXP6iOVx57sy8HC4q2XyZZaA
% Crystallography, Morphology, and Martensite Transformation of Prior
% Austenite in Intercritically Annealed High-Aluminum Steel>
%
% See also
% calcParent2Child
%

noOpt = ~check_option(varargin,{'p2c','c2c'});
threshold = get_option(varargin,'threshold',5*degree);
quant = get_option(varargin,'quantile',0.5);

if ~isempty(job.p2c), p2c0 = job.p2c; end
p2c0 = getClass(varargin,'orientation',p2c0);

if noOpt && any(job.isTransformed)

  p2c = fitReconstruction(job,p2c0,varargin{:});

else

  % get p2c from parent 2 child OR
  if nnz(job.ebsdPrior.phaseId==job.parentPhaseId) > 0.01 * length(job.ebsdPrior) ...
      && (noOpt || check_option(varargin,'p2c'))
  
    p2cPairs = neighbors(job.grains(job.csParent),job.grains(job.csChild));
  
    p2c = inv(job.grains(p2cPairs(:,2)).meanOrientation) .* ...
      job.grains(p2cPairs(:,1)).meanOrientation;
  
    for k = 1:3
      omega = angle(p2c,p2c0);
      ind = omega < min(threshold, quantile(omega, quant));
      p2c0 = mean(p2c(ind));
    end
  
    if check_option(varargin,'peakFitting')    
      mdf = calcDensity(p2c(ind),'halfwidth',1*degree);
      p2c0 = steepestDescent(-mdf,p2c0);
    end
  
    p2cData = p2c0;
  
  else % some default parent2child orientation relationship
  
    p2cData = [];
  
  end

  % consider also child to child 
  if (noOpt && angle(p2c0)>5*degree) || check_option(varargin,'c2c') 

    % get neighboring grain pairs
    [c2cPairs, oriChild] = getC2CPairs(job, varargin{:});
  
    % compute c2c misorientation
    mori = inv(oriChild(:,1)) .* oriChild(:,2);

    % ignore pairs with misorientation angle smaller then 5 degree
    mori(mori.angle < 5 * degree) = [];
  
    if ~isempty(job.p2c), p2c0 = job.p2c; end
    p2c0 = getClass(varargin,'orientation',p2c0);
  
    % compute an optimal parent to child orientation relationship
    p2c = calcParent2Child(mori,p2c0,varargin{:});
  
    % combine p2c and c2c orientation relationships
    if ~isempty(p2cData) && ~check_option(varargin,'noP2C')
    
      p2c = mean([p2c,p2cData],'weights',[length(c2cPairs),length(p2cPairs)]);
    
    end    
  
  else 

    p2c = p2c0;
  
  end

end

% compute new variantMap
if ~isempty(job.p2c) && length(p2c.variants) == length(job.p2c.variants)
  [~,new2old] = min(angle_outer(p2c.variants,job.p2c.variants,'noSym1'),[],2);
  p2c.opt.variantMap = new2old;
end

% update p2c
job.p2c = p2c;

end

function p2c = fitReconstruction(job,p2c,varargin)
% the OR as the mean misorientation between certain child grains and their parent grains

child = find(job.isTransformed); n = numel(child);
c = job.grainsPrior(child).meanOrientation; P = job.grains(job.mergeId(child)).meanOrientation;
a = min(job.grainsPrior(child).numPixel,50);

% parent grains, connected child grains of one parent orientation
loc = zeros(max(job.grainsPrior.id)+1,1); loc(job.grainsPrior.id(child)+1) = 1:n;
pairs = loc(neighbors(job.grainsPrior)+1); pairs = pairs(all(pairs,2),:);
same = angle(P(pairs(:,1)),P(pairs(:,2))) < 2.5*degree;
g = conncomp(graph(pairs(same,1),pairs(same,2),[],n)).';
[~,o] = sort(a,'descend'); [~,first] = unique(g(o)); Pg = P(o(first));
Pg = groupMean(P,Pg);

% certain child grains fit their parent grain within 4 k and every neighbouring one 4 k worse
d = angle(inv(c) .* Pg(g),p2c); k = max(median(d)/1.6,0.7*degree);
b = unique([pairs(:,1) g(pairs(:,2)); pairs(:,2) g(pairs(:,1))],'rows'); b = b(b(:,2) ~= g(b(:,1)),:);
other = accumarray(b(:,1),angle(inv(c(b(:,1))) .* Pg(b(:,2)),p2c),[n 1],@min,inf);
certain = d < min(4*k,5*degree) & other > d + 4*k;
if nnz(certain) < get_option(varargin,'minCertain',100)
  warning('Only %d certain child grains, the orientation relationship remains as it is.',nnz(certain));
  return
end

for iter = 1:50

  Q = Pg(g); m = project2FundamentalRegion(inv(c(certain)) .* Q(certain),p2c);
  new = mean(quaternion(m),'weights',a(certain)); new = orientation(new,p2c.CS,p2c.SS);
  step = angle(new,p2c); p2c = new;
  if step < 0.005*degree, break; end

  % the parent grains as the mean of what their child grains predict
  Pg = groupMean(calcParent(c,Q,p2c),Pg);

end

  function M = groupMean(x,ref)
    % mean of the orientations x by parent grain
    r = quaternion(ref(g)); q = quaternion(project2FundamentalRegion(x,ref(g))); q = q .* sign(dot(q,r)) .* a;
    S = @(v) accumarray(g,v);
    M = orientation(normalize(quaternion(S(q.a),S(q.b),S(q.c),S(q.d))),ref.CS);
  end

end
