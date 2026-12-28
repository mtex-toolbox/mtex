function [ind,d] = find(v,w,epsilon_or_k,varargin)
% return index of all points in an epsilon neighborhood of a vector
%
% Syntax
%   ind = find(v,w)         % find closest point out of v to w
%   ind = find(v,w,epsilon) % find all points out of v in an epsilon neighborhood of w
%   ind = find(v,w,k)       % find k nearest points out of v to w
%
% Input
%  v, w         - @orientation
%  epsilon_or_k - epsilon or k (see below), depending on what the user wants
%  epsilon      - double
%  k            - int32
%
% Output
%  ind          - numel(w) × k array of *distinct* indices into v for k
%                 nearest neighbors,
%               - numel(w) × numel(v) sparse logical incidence matrix for
%                 region search
%  d            - numel(w) × k double array for k nearest neighbors,
%               - numel(w) × numel(v) sparse double array for region search
%                 (0 whenever ind is 0)
%
% Note that antipodal symmetry is taken from v.antipodal, there is no
% 'antipodal' option.
%

if nargin==2, epsilon_or_k=1; end

% k is documented as int32 - cast it, as integer types do not survive the
% arithmetic below
epsilon_or_k = double(epsilon_or_k);

v = reshape(v, [], 1);
w = reshape(w, [], 1);

if ~isa(w,'orientation')
  w = orientation(w,v.CS,v.SS);
end

v.CS = v.CS.properGroup;
v.SS = v.SS.properGroup;
w.CS = w.CS.properGroup;
w.SS = w.SS.properGroup;

% check for matching symmetries - == is handle identity, eqTol compares the axes
if ~all(eqTol(v.CS,w.CS)) || ~all(eqTol(v.SS,w.SS))
  error('MTEX:find:symmetryMismatch','The symmetries have to coincide.')
end

nV = numel(v);
isK = (floor(epsilon_or_k) == epsilon_or_k);
if isK && epsilon_or_k > nV
  error('MTEX:find:tooManyNeighbours',...
    'Cannot search for the %d nearest points out of only %d.',epsilon_or_k,nV)
end

% search among copies of v with a single symmetry, id is the point of every copy
v0 = v; w0 = w;     % as given, needed for the fallback below
[v,w,id] = foldSymmetry(orientation(v),orientation(w));

% decide for tolerance epsilon
fR = fundamentalRegion(v.CS,v.SS);
if ~isK
  epsilon = epsilon_or_k;
elseif check_option(varargin,'worstCaseError')
  epsilon = fR.maxAngle/2;
else
  % twice the expected epsilon for uniform distributed points
  epsilon = 2 * (6*pi*epsilon_or_k / v.CS.numSym / v.SS.numSym / numel(v))^(1/3);
end

% project v to fundamental region with some band of tolerance omega
v = v.symmetrise;
isIn = fR.checkInside(v,'tolerance',epsilon+1e-4);
v = v.subSet(isIn);
v = v.subSet(':');
[~,j] = find(isIn);
id = reshape(id(j),[],1);     % a column, so that id(ind) keeps the shape of ind

% w project to fundamental region
wq = quaternion(project2FundamentalRegion(w));
vq = quaternion(v);

if isK

  % find points on fundamental region
  [ind,d] = findDistinct(vq,wq,epsilon_or_k,id,varargin{:});

  % determine not correctly classified points and search again for them
  nCC = max(d,[],2) > min(pi-angle(wq,fR.N) + epsilon,[],2);
  % nCC is empty when the fundamental region is unbounded, i.e. fR.N is empty
  if any(nCC(:)) && ~check_option(varargin,'worstCaseError')
    if nnz(nCC)<100
      % angle() takes both symmetries and the antipodal flag of v into account
      [d2,ind2] = mink(angle(w0.subSet(nCC),v0.'),epsilon_or_k,2);
    else
      [ind2,d2] = find(v0,w0.subSet(nCC),epsilon_or_k,'worstCaseError');
    end
    ind(nCC,:) = ind2;
    d(nCC,:) = d2;
  end

else

  % find points on fundamental region
  [ind,d] = find@quaternion(vq,wq,epsilon_or_k,varargin{:});
  [ind,d] = collapseEps(ind,d,id,nV);

end

end

% -------------------------------------------------------------------------
function [v,w,id] = foldSymmetry(v,w)
% The search deals with a single non trivial symmetry. The inversion of
% antipodal points and the smaller of two non trivial symmetries become copies
% of the points v, id is the point of every copy.

cs = v.CS; ss = v.SS;
id = 1:numel(v);
if ~v.antipodal && (numSym(cs) == 1 || numSym(ss) == 1), return; end

% each case gives copies × points; not the default symmetries, these are
% singletons the user may have changed
if numSym(cs) >= numSym(ss)
  copies = ss*v;
  if v.antipodal    % requires CS == SS
    vi = inv(v); vi.CS = cs; vi.SS = ss;
    copies = [copies; ss*vi];
  end
  copies.SS = specimenSymmetry; w.SS = copies.SS;
else
  copies = (v*cs).';
  copies.CS = crystalSymmetry('1'); w.CS = copies.CS;
end

id = repmat(id,size(copies,1),1);
v = reshape(copies,[],1);
v.antipodal = false; w.antipodal = false;

end

% -------------------------------------------------------------------------
function [ind,d] = findDistinct(vq,wq,k,id,varargin)
% The k nearest distinct points, id(i) is the point vq(i) is a copy of. Copies
% are seldom among the nearest, so only queries with fewer than k distinct
% candidates ask for more.

M = numel(wq);
ind = zeros(M,k);
d = inf(M,k);
if isempty(id), return; end

% one KD tree of the points quaternion/find searches
searched = [-vq;vq];
searcher = pointSearch(searched.abcd);

% k * the largest number of copies always holds k distinct points
kMax = min(k * max(accumarray(id,1)), numel(id));
kSub = min(k, kMax);
open = (1:M).';
while ~isempty(open)

  % queries per batch for about 2 GB, at roughly 200 bytes per candidate: the
  % indices, the distances, the candidates themselves and the sort in collapseK
  nb = max(1,floor(2 * 2^30 / (200 * kSub)));
  for first = 1:nb:numel(open)
    I = open(first:min(first + nb - 1,numel(open)));
    [indB,dB] = find(vq,wq.subSet(I),kSub,'searcher',searcher,varargin{:});
    % for a single query the indices come as a row and the distances as a column
    [ind(I,:),d(I,:)] = collapseK(reshape(id(indB),[],kSub),reshape(dB,[],kSub),k);
  end

  if kSub == kMax, break; end
  open = open(~isfinite(d(open,k)));
  kSub = min(2 * kSub, kMax);
end

end

% -------------------------------------------------------------------------
function [ind,d] = collapseK(ind,d,k)
% Reduce the candidates ind / d to the k nearest *distinct* entries of ind.
% Rows with fewer than k distinct entries are padded with 0 / Inf.

[M,kSub] = size(ind);

% do not rely on the search returning its candidates sorted
[d,p] = sort(d,2);
rows = repmat((1:M).',1,kSub);
ind = ind(sub2ind([M kSub],rows,p));

% sort is stable, hence within a run of equal indices the first one carries
% the smallest distance - diff == 0 flags exactly the redundant candidates
[indS,ord] = sort(ind,2);
isRep = [false(M,1), diff(indS,1,2)==0];
rep = false(M,kSub);
rep(sub2ind([M kSub],rows,ord)) = isRep;

keep = ~rep;
pos = cumsum(keep,2);      % target column of every kept candidate
sel = keep & pos <= k;

lin = find(sel);
[r,~] = ind2sub([M kSub],lin);
newInd = zeros(M,k); newD = inf(M,k);
tgt = sub2ind([M k],r,pos(lin));
newInd(tgt) = ind(lin);
newD(tgt) = d(lin);

ind = newInd; d = newD;

end

% -------------------------------------------------------------------------
function [ind,d] = collapseEps(ind,d,map,nOut)
% Collapse the columns of the incidence matrix ind and of the distance
% matrix d onto nOut original points. Columns that collapse onto the same
% point keep the *smallest* distance - ind*map would sum them up instead.

M = size(ind,1);

% take the triplets from ind, not from d: a sparse d does not store an exact
% zero distance, which is precisely the case of w sitting on a point of v
[r,c] = find(ind);
if isempty(r)
  ind = logical(sparse(M,nOut));
  d = sparse(M,nOut);
  return
end
r = r(:); c = c(:);
% d(...) follows the orientation of d when d is a vector, hence the reshape
dv = reshape(full(d(sub2ind(size(d),r,c))),[],1);
c = reshape(map(c),[],1);

% keep the minimum per (row,column) pair
key = (c-1)*M + r;
[~,p] = sortrows([key dv]);
r = r(p); c = c(p); dv = dv(p); key = key(p);
first = [true; diff(key)~=0];

% build ind and d from the same triplets, so that d is 0 exactly where ind is
ind = sparse(r(first),c(first),true,M,nOut);
d = sparse(r(first),c(first),dv(first),M,nOut);

end

function test

% construct data
cs = crystalSymmetry('321');
ss = crystalSymmetry('222');
ap = {};

omega = 1*degree;
K=4;

rng(0)
v = orientation.rand(1e5,cs,ss);
w = orientation.rand(10,cs,ss);


[ind,d] = find(v,w,omega)


% compute with distances
d2 = angle(w,v.');

ind2 = sparse(d2 < omega)
d2 = d2(ind2)

[d3,ind3] = mink(d2,K,2) 

end