function [p2c, omega] = calcParent2Child(mori,p2c,varargin)
% fit the parent to child orientation relationship to child to child misorientations
%
% Syntax
%
%   % from pairs of neighbouring child orientations, one pair per row
%   p2c = calcParent2Child(childOri,p2c0)
%
%   p2c = calcParent2Child(c2c,p2c0)                  % from child to child misorientations
%   p2c = calcParent2Child(c2c,p2c0,'quantile',0.8)   % fit to the best 80 percent
%
%   % start the iteration at p2c0 instead of searching the fundamental zone
%   p2c = calcParent2Child(c2c,p2c0,'local')
%
%   [p2c, fit] = calcParent2Child(c2c,p2c0) % also the misfit of every misorientation
%
% Input
%  childOri - n x 2 child @orientation, pairs of neighbours
%  c2c      - child to child mis@orientation
%  p2c0     - initial guess of the parent to child orientation relationship
%
% Output
%  p2c      - parent to child orientation relationship
%  fit      - disorientation angle between all c2c misorientations and the computed one
%
% Options
%  local        - iterate from p2c0 only, skipping the fundamental zone scan
%  maxIteration - maximum number of iterations (default - 30)
%  quantile     - fraction of the misorientations the fit is based on (default 0.5)
%  threshold    - misorientations misfitting by more are treated as outliers (default - inf)
%  maxSample    - fit on at most this many misorientations (default - 50000)
%  searchResolution - grid resolution of the global scan (default - 4*degree)
%  scanSample   - misorientations used to rank basins during the scan (default - 250)
%  numLocal     - basins of the scan that are fitted locally (default - 5)
%
% References
%
% * Tuomo Nyyssönen, <https://www.researchgate.net/deref/http%3A%2F%2Fdx.doi.org%2F10.1007%2Fs11661-018-4904-9?_sg%5B0%5D=gRJGzFvY4PyFk-FFoOIj2jDqqumCsy3e8TU6qDnJoVtZaeUoXjzpsGmpe3TDKsNukQYQX9AtKGniFzbdpymYvzYwhg.5jfOl5Ohgg7pW_6yACRXN3QiR-oTn8UsxZjTbJoS_XqwSaaB7r8NgifJyjSES2iXP6iOVx57sy8HC4q2XyZZaA
% Crystallography, Morphology, and Martensite Transformation of Prior
% Austenite in Intercritically Annealed High-Aluminum Steel>
%
% * objective, algorithm and convergence: docs/adr/0005-parent-to-child-fit.md
%

% compute misorientations if pairs of orientations are given
if isa(mori.SS, 'specimenSymmetry'), mori = inv(mori(:,1)) .* mori(:,2); end

threshold = get_option(varargin,'threshold',inf);
quant = get_option(varargin,'quantile',0.5);
maxIt = get_option(varargin,'maxIteration',30);

% outliers are capped, not dropped, so that the misfit stays a function of p2c alone
tau = 1 - cos(min(threshold,pi));

% subsample once - redrawing inside the loop would make successive misfits incomparable
moriAll = mori;
mori = subSample(mori,get_option(varargin,'maxSample',50000));
h = ceil(quant * length(mori));

% the iteration is local, so a bad p2c0 costs more than the scan does
if check_option(varargin,'local')
  [p2c,fitState] = fitLocal(mori,p2c,h,tau,maxIt);
else
  [p2c,fitState] = globalSearch(mori,p2c,h,tau,maxIt,varargin{:});
end
vdisp(['  ' fillStr(char(p2c,'Euler'),22) xnum2str(acos(1-fitState.fit)./degree)],varargin{:})
vdisp(' ',varargin{:});

if nargout > 1
  s = misfit(moriAll,p2c,length(moriAll),tau);
  omega = s.omega;
end

end

% ---------------------------------------------------------------------------------

function [p2c,s] = fitLocal(mori,p2c,h,tau,maxIt)
% fixed point iteration from p2c, s the misfit it ends at

s = misfit(mori,p2c,h,tau);
for k = 1:maxIt

  % every misorientation together with its variant is a measurement of p2c
  if ~any(s.ind), break; end
  pTrial = orientation(mean(s.vote(s.ind)),p2c.CS,p2c.SS);

  % the update is a fixed point step, not a descent step - backtrack until it descends
  % ties are accepted, otherwise rounding at a flat minimum stops the step test early
  % the full step is always tried, halved steps only down to 0.01 degree
  t = 1; ok = s.fit * (1 + 1e-9); new = [];
  while t == 1 || t >= max(2^-7, 0.01*degree / angle(pTrial,p2c))
    pNew = mean([p2c,pTrial],'weights',[1-t t]);
    new = misfit(mori,pNew,h,tau);
    if new.fit <= ok, break; end
    t = t/2; new = [];
  end
  if isempty(new), break; end

  step = angle(pNew,p2c); p2c = pNew; s = new;
  if step < 0.01*degree, break; end

end

end

% ---------------------------------------------------------------------------------

function s = misfit(mori,p2c,h,tau)
% trimmed chordal misfit of mori to the c2c variants of p2c, the inliers and their votes for p2c

% the identity variant is c2c = id whatever p2c is, so it fits nothing and only damps, and of
% variants equal up to symmetry the first counts
V = reshape(p2c.variants,[],1); c2c = p2c .* inv(V);
[~,first] = max(dot_outer(c2c,c2c) > 1 - 1e-12,[],2);
keep = angle(c2c) >= 1e-3*degree & first == (1:length(V)).';
V = quaternion(V(keep)); c2c = quaternion(c2c(keep));

% the residuals are exact below 10 degree; where the trimmed set reaches beyond, all are computed
for cap = [10*degree pi]
  [s.omega, s.vote] = nearestCopy(mori,c2c,V,cap);
  r = min(1-cos(s.omega),tau); rs = sort(r); rh = rs(min(h,numel(rs)));
  if rh < 1 - cos(cap), break; end
end

% cut on the residual value, not on the rank - ties would make the inlier set order dependent
s.ind = r <= rh;
s.fit = mean(r(s.ind));
s.ind = s.ind & r < tau;

end

% ---------------------------------------------------------------------------------

function [omega,vote] = nearestCopy(mori,c2c,V,cap)
% angle of misorientations to the nearest copy g*c*h of the c2c variants, exact below cap, and the
% vote for p2c, the equivalent of the misorientation next to the variant c times its child variant

[m,S] = nearIdentity(mori);
[y,k,h] = closeCopies(c2c,S,cap);
Y = S(:) .* reshape(y,1,[]) .* inv(S(:)); W = S(:) .* reshape(S(h) .* V(k),1,[]);

% in blocks that stay in the cache
Y = [Y.a(:) Y.b(:) Y.c(:) Y.d(:)]; M = [m.a(:) m.b(:) m.c(:) m.d(:)].'; d = zeros(length(m),1); i = d;
for b = 1:500:length(m)
  r = b:min(b+499,length(m)); [d(r),i(r)] = max(abs(Y * M(:,r)),[],1);
end
omega = 2*acos(min(d,1));
vote = inv(S(mod(i-1,length(S))+1)) .* m .* W(i);

end

% ---------------------------------------------------------------------------------

function [m,S] = nearIdentity(mori)
% the equivalent mori * inv(s) nearest the identity, S the child symmetries

S = quaternion(mori.CS.properGroup.rot); S = S(:); q = quaternion(mori); q = q(:);
[~,j] = max(abs(dotMat(q,S)),[],2); m = q .* inv(S(j));

end

% ---------------------------------------------------------------------------------

function [y,k,h] = closeCopies(c2c,S,cap)
% the equivalents y = c2c(k) * inv(S(h)) whose conjugates s*y*inv(s) come within cap of a
% misorientation nearest the identity: only if angle(y,id) <= angle(y,s) + 2 cap for all s

A = acos(min(abs(dotMat(c2c,S)),1));
[h,k] = find((A <= min(A,[],2) + cap + 1e-9).'); y = c2c(k) .* inv(S(h));

end

% ---------------------------------------------------------------------------------

function d = dotMat(p,q)
d = [p.a(:) p.b(:) p.c(:) p.d(:)] * [q.a(:) q.b(:) q.c(:) q.d(:)].';
end

% ---------------------------------------------------------------------------------

function [p2c,best] = globalSearch(mori,p2c,h,tau,maxIt,varargin)
% scan the misorientation fundamental zone, then locally fit the best basins

res = get_option(varargin,'searchResolution',4*degree);
nBasin = get_option(varargin,'numLocal',5);

% the scan only has to rank basins, so a subsample is enough
sub = subSample(mori,get_option(varargin,'scanSample',250));
hSub = max(1,ceil(h / length(mori) * length(sub)));

g = reshape(orientation(equispacedSO3Grid(p2c.CS,p2c.SS,'resolution',res)),[],1);

% conjugating the parent group directly avoids a variants call per grid point - the
% duplicates that variants would remove cannot change a minimum over the variants
P = quaternion(p2c.CS.properGroup.rot); P = reshape(P(angle(P) > 1e-3*degree),1,[]);
q = quaternion(g); c2c = q .* inv(P) .* inv(q);

% distances beyond 10 degree may come out too large, which only moves a poor grid point back
[m,S] = nearIdentity(sub); M = reshape(inv(S) .* reshape(m,1,[]) .* S,[],1); M = [M.a M.b M.c M.d];
[y,k] = closeCopies(c2c(:),S,10*degree); k = mod(k-1,length(g))+1; [k,o] = sort(k); y = y(o); Y = [y.a y.b y.c y.d].';
last = cumsum(accumarray(k,1)); fit = zeros(length(g),1); from = 1;
for j = 1:length(g)
  d = max(reshape(max(abs(M * Y(:,from:last(j))),[],2),length(S),[]),[],1); from = last(j) + 1;
  r = sort(min(2 - 2*min(d,1).^2,tau)); fit(j) = mean(r(1:hSub));
end

% the best grid basins, separated from each other but not from p2c0, whose basin may
% lie next to a deeper one
[~,order] = sort(fit);
seed = g(order(1));
for j = order(:).'
  if length(seed) >= nBasin, break; end
  if min(angle(seed,g(j))) > res, seed = [seed; g(j)]; end %#ok<AGROW>
end

% always fit from p2c0 too
seed = [p2c; seed];

% progress in candidate fits - a fit on all the data takes about as long as three
pC = progressCounter(length(seed)+6,'caption',' fitting the orientation relationship: ',varargin{:});

% iterating a candidate only has to reach its basin, so it may use a subsample
pSub = subSample(mori,3000); hLocal = ceil(h/length(mori)*length(pSub));
fit = zeros(size(seed));
for j = 1:length(seed)
  seed(j) = fitLocal(pSub,seed(j),hLocal,tau,maxIt);
  fit(j) = misfit(mori,seed(j),h,tau).fit;
  pC.show(j);
end

% the subsample moves the basins' minima by different amounts, so the two best
% candidates are refined on all the data before one is chosen
[~,order] = sort(fit); best.fit = inf;
for i = 1:min(2,length(order))
  [pj,s] = fitLocal(mori,seed(order(i)),h,tau,maxIt);
  if s.fit < best.fit, best = s; p2c = pj; end
  pC.show(length(seed)+3*i);
end

end

% ---------------------------------------------------------------------------------

function mori = subSample(mori,n)
% deterministic stand in for a random subsample
%
% a random draw would make two calls on the same data disagree, and picking every
% k-th row would make the answer depend on the row order - striding an angle sorted
% list depends only on the misorientations themselves and spans their distribution

if length(mori) <= n, return; end

[~,order] = sort(angle(mori));
mori = mori(order(unique(round(linspace(1,length(mori),n)))));

end
