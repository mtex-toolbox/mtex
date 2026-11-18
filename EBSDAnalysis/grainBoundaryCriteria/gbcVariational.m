classdef gbcVariational < grainBoundaryCriterion
% gbcVariational  grains as the minimiser of boundary length against orientation jumps
%
% The grains minimise
%
%   E = length of the boundaries + sum over the uncut pairs of min((s/delta)^2,1/share)
%
% where s is the jump of the orientation between two neighbouring pixels
% less the slope the parallel pairs on the adjacent grid lines predict, and
% after an edge preserving smoothing. A boundary is drawn where the jump
% across it exceeds delta, and it continues through weaker stretches as long
% as share of the closed boundary jumps by delta. A boundary smeared over
% several pixels counts once: consecutive jumps along a grid line that turn
% the same way are summed up and placed on the pair in their middle.
%
% Like @gbcFMC this criterion labels the whole map at once, phase by phase,
% and reports for every pair whether both pixels got the same label. It
% works on square and hexagonal grids.
%
% Syntax
%   grains = calcGrains(ebsd,'variational',1.5*degree)
%   grains = calcGrains(ebsd,'variational',1.5*degree,'share',0.8)
%   grains = calcGrains(smooth(ebsd,l1TVFilter),'variational',2*degree)
%   gbc = gbcVariational(1.5*degree,'share',0.6)
%
% Input
%  delta - jump at which a boundary pays for its length (1.5 degree)
%
% Options
%  share    - least share of a closed boundary that jumps by delta, within (0.5,1] (0.6)
%  minPixel - a smaller region joins the neighbour it differs least from (1)
%
% When to use it
%
% * boundaries smeared over one to three pixels, where a threshold finds two
%   boundaries or none
% * a threshold close to the orientation noise: delta may go down to three
%   noise levels, and one delta serves maps of different noise
% * grains bent by an orientation gradient, which a threshold cuts into terraces
%
% On a map of little noise |'angle'| with |'closeInnerBoundary'| finds more
% of the low angle boundaries of a subgrain structure. A measured map with
% orientation noise is best denoised first, by smooth(ebsd,l1TVFilter); the
% smoothing in here only measures the jumps. The time is that of
% |'closeInnerBoundary'| on maps of a few hundred grains and several times
% that on deformed maps, where the regions to split are large.
%
% See also
% EBSD/calcGrains gbcAngle gbcFMC l1TVFilter

properties
  delta = 1.5*degree  % jump at which a boundary pays for its length
  share = 0.6         % least share of a closed boundary that jumps by delta
  minPixel = 1        % smaller regions join the neighbour they differ least from
end

methods

  function obj = gbcVariational(varargin)
    if nargin >= 1 && isnumeric(varargin{1}) && ~isempty(varargin{1})
      obj.delta = varargin{1};
    else
      obj.delta = get_option(varargin,'variational',obj.delta,'double');
    end
    obj.share = get_option(varargin,'share',obj.share,'double');
    obj.minPixel = get_option(varargin,'minPixel',obj.minPixel,'double');
    assert(obj.share > 0.5 && obj.share <= 1,'gbcVariational:share', ...
      'share has to be within (0.5,1], below it single pixels are cut out along every boundary');
  end

  function tf = evaluatesPairs(obj) %#ok<MANU>
    % the minimiser labels the graph it is handed, a few diagonal pairs are no map
    tf = false;
  end

  function tf = handlesMinPixel(obj) %#ok<MANU>
    % a region below minPixel is merged with the neighbour it differs least from
    tf = true;
  end

  function obj = setMinPixel(obj,minPixel)
    obj.minPixel = minPixel;
  end

end

methods (Access = protected)

  function out = doEvaluate(obj,ebsd,i,j)

    out = zeros(size(i));
    phaseId = ebsd.phaseId;
    pos = ebsd.rot2Plane * ebsd.pos;
    xy = [pos.x(:) pos.y(:)];

    for p = 1:numel(ebsd.phaseMap)

      cs = ebsd.CSList(p);

      % neighbouring cells with the same phase
      ind = phaseId(i) == p & phaseId(j) == p;
      if ~any(ind(:)), continue, end

      if cs.isIndexed
        out(ind) = sameGrain(quaternion(ebsd.rotations),cs,xy,i(ind),j(ind),obj);
      else
        out(ind) = 1;
      end
    end
  end

end

end

function same = sameGrain(q,cs,xy,i,j,obj)
% do the two pixels of every pair lie in the same grain of the minimiser

[id,~,ij] = unique([i(:); j(:)]);
N = numel(id); P = numel(i);
q = q(id); xy = double(xy(id,:));

% every pair points into the upper half plane
i = ij(1:P); j = ij(P+1:end);
d = xy(j,:) - xy(i,:); h = min(vecnorm(d,2,2));
flip = d(:,2) < -h/8 | (abs(d(:,2)) <= h/8 & d(:,1) < 0);
[i(flip),j(flip)] = deal(j(flip),i(flip)); d(flip,:) = -d(flip,:);

% misorientation vector of every pair
t = double(log(project2FundamentalRegion(inv(q(i)).*q(j),cs)).xyz);

% noise level of a pair, its squared length being chi square with three degrees of freedom
sigma = max(median(vecnorm(t,2,2))/sqrt(2*2.366),1e-5);

% the grid directions are the frequent pair directions, sorted by angle
[~,r,k] = unique(round(4*d/h),'rows'); n = accumarray(k,1);
e = d(r(n >= max(n)/2),:); [~,o] = sort(atan2(e(:,2),e(:,1))); e = e(o,:); K = size(e,1);

% k numbers the direction of every pair along the grid, a pair across filled pixels included
[x,k] = min(abs(d*[e(:,2) -e(:,1)].'),[],2); k(x > h^2/8) = 0;
e = [e; -e];

% neighbour and pair of every pixel in every grid direction, the last row and P+1 standing for
% none, the nearest written last
[~,o] = sort(vecnorm(d,2,2),'descend'); on = o(k(o) > 0);
nb = repmat(N+1,N+1,2*K); ps = repmat(P+1,N+1,2*K);
ind = sub2ind(size(nb),[i(on); j(on)],[k(on); k(on)+K]);
nb(ind) = [j(on); i(on)]; ps(ind) = [on; on];

t = removeSlope(t,sigma,d,e,h,i,k,nb,ps);

% edge preserving smoothing: every pixel moves towards its neighbours within c noise levels
a = [i; j]; b = [j; i]; m = zeros(N,3);
for c = 2 * 2.^(-(0:7)/2)
  dm = [t; -t] + m(b,:) - m(a,:);
  W = sparse(a,1:2*P,exp(-sum(dm.^2,2)/(2*(c*sigma)^2)),N,2*P);
  m = m + (W*dm) ./ (full(sum(W,2)) + 1);
end
J = t + m(j,:) - m(i,:); s = vecnorm(J,2,2);

s = integrateRuns(s,J,q,cs,i,j,k,ps,obj.delta);

% the stencil: the pairs, the sums of two neighbouring grid directions, on a square grid the knight moves
paths = {[0 1]}; if K == 2, paths = {[0 1],[0 1 0],[1 0 1]}; end
a = i; b = j; sb = s; cl = k; v = e(1:K,:); s1 = [s; 0];
for path = paths
  for kk = 1:K
    pk = mod(kk + path{1} - 1,2*K) + 1;
    [c1,m1] = walk(nb,ps,s1,pk); [c2,m2] = walk(nb,ps,s1,fliplr(pk));
    c = min(c1,c2); ok = c <= N & c ~= (1:N).';
    v = [v; sum(e(pk,:),1)]; %#ok<AGROW>
    a = [a; find(ok)]; b = [b; c(ok)]; sb = [sb; max(m1(ok),m2(ok))]; %#ok<AGROW>
    cl = [cl; repmat(size(v,1),nnz(ok),1)]; %#ok<AGROW>
  end
end

% Cauchy-Crofton weights of the stencil, a pair off the grid directions counts as one along them
[as,o] = sort(mod(atan2(v(:,2),v(:,1)),pi)); gap = diff([as; as(1)+pi]);
w(o,1) = (gap + gap([end 1:end-1])) / 2;
w = w .* abs(det(e(1:2,:))) ./ (2*h*vecnorm(v,2,2)); cl(cl == 0) = 1;

% what a unit of boundary gains over its length, and what cutting a bond changes E by
gain = min((sb/obj.delta).^2,1/obj.share) - 1;
c = -w(cl) .* gain;

% start from the pixels connected by small jumps, then merge and split while E falls,
% first freely, then with the regions below minPixel merged
L = conncomp(graph(i(s < obj.delta/2),j(s < obj.delta/2),[],N)).';
for minPixel = unique([1 obj.minPixel])
  for it = 1:4
    L = mergeRegions(L,a,b,c,s,minPixel);
    [L,nSplit] = splitRegions(L,a,b,c,i,j,s,J,gain(1:P),minPixel);
    if nSplit == 0, break; end
  end
end
L = mergeRegions(L,a,b,c,s,obj.minPixel);
L = moveParts(L,a,b,c,i,j,s,obj);

same = L(i) == L(j);

end

function s = integrateRuns(s,J,q,cs,i,j,k,ps,delta)
% consecutive pairs of a grid line that turn the same way are one boundary,
% its jump is the length of their sum and sits on the pair in its middle

P = numel(i); K = size(ps,2)/2; on = find(k > 0);
s1 = [s; 0]; J1 = [J; 0 0 0];

% the pair before along the line
pr = repmat(P+1,P,1); pr(on) = ps(sub2ind(size(ps),i(on),k(on)+K));

% the turn across both pairs, above 10 degree taken from the orientations
in = [k > 0 & s > delta/2; false];
both = find(in(1:P) & in(pr));
turn = vecnorm(J(both,:) + J1(pr(both),:),2,2);
big = max(s(both),s1(pr(both))) > 10*degree;
turn(big) = angle(orientation(q(i(pr(both(big)))),cs),orientation(q(j(both(big))),cs));
both = both(turn >= 0.9*(s(both) + s1(pr(both))));

% number the runs from their first pair on, cum the jump summed up so far
first = in(1:P); first(both) = false; f = find(first);
next = zeros(P,1); next(pr(both)) = both;
run = zeros(P,1); run(f) = 1:numel(f); cum = s;
while ~isempty(f)
  f = nonzeros(next(f));
  run(f) = run(pr(f)); cum(f) = cum(pr(f)) + s(f);
end

r = find(run);
R = sparse(run(r),1:numel(r),1);
tot = vecnorm(R*J(r,:),2,2); half = R*s(r)/2;
% a run is one boundary where its sum holds 0.9 of its jumps
r = r(tot(run(r)) >= 1.8*half(run(r)));
mid = cum(r) >= half(run(r)) & cum(r) - s(r) < half(run(r));
s(r) = mid .* tot(run(r));

end

function [c,m] = walk(nb,ps,s1,path)
% end pixel and largest jump of a path of grid directions from every pixel
N1 = size(nb,1); c = (1:N1-1).'; m = zeros(N1-1,1);
for k = path
  m = max(m,s1(ps(c + (k-1)*N1)));
  c = nb(c + (k-1)*N1);
end
end

function L = mergeRegions(L,a,b,c,s,minPixel)
% regions with a common pair merge while it lowers E: every region picks
% the neighbour it gains most with, mutual picks merge. Then the regions
% below minPixel join the neighbour with the least mean jump across their
% common boundary

[~,~,L] = unique(L); n = max(L); P = numel(s);
cut = find(L(a) ~= L(b));
A = sparse(L(a(cut)),L(b(cut)),c(cut),n,n); A = A + A.';
cut = cut(cut <= P);
D = sparse(L(a(cut)),L(b(cut)),1,n,n); D = D + D.';
sz = accumarray(L,1);

root = (1:n).';
while true
  [gain,best] = max(A .* (D > 0),[],2);
  r = find(gain > 1e-9); r = r(best(best(r)) == r & r < best(r));
  if isempty(r)
    % sorted by mean jump the best neighbour of a small region is written last
    [r,nb] = find(D); k = sz(r) < minPixel; r = r(k); nb = nb(k);
    B = sparse(root(L(a(1:P))),root(L(b(1:P))),s,size(A,1),size(A,1)); B = B + B.';
    k = sub2ind(size(B),r,nb);
    [~,o] = sort(full(B(k)) ./ full(D(k)),'descend');
    best = (1:size(A,1)).'; best(r(o)) = nb(o);
    r = find(best(best) == (1:size(A,1)).' & (1:size(A,1)).' < best | sz(best) >= minPixel & sz < minPixel);
    if isempty(r), break; end
  end
  map = (1:size(A,1)).'; map(r) = best(r); [~,~,map] = unique(map);
  S = sparse(1:numel(map),map,1);
  A = S.'*A*S; A = A - diag(diag(A));
  D = S.'*D*S; D = D - diag(diag(D));
  sz = S.'*sz; root = map(root);
end
L = root(L);

end

function L = moveParts(L,a,b,c,i,j,s,obj)
% a part of a region held together by small jumps moves to a neighbouring
% region where E falls and its region stays in one piece of minPixel
% pixels. Per round a region takes part in one move, the one gaining most,
% so the moves of a round do not change each other's gain

N = numel(L);
for round = 1:50
  [~,~,L] = unique(L); nR = max(L);
  in = s < obj.delta/2 & L(i) == L(j);
  part = conncomp(graph(i(in),j(in),[],N)).'; nP = max(part);
  own = accumarray(part,L,[nP 1],@max);

  % bonds of every part into every region, and the regions it touches
  x = find(part(a) ~= part(b));
  M = sparse([part(a(x)); part(b(x))],[L(b(x)); L(a(x))],[c(x); c(x)],nP,nR);
  x = find(L(i) ~= L(j));
  [p,r] = find(sparse([part(i(x)); part(j(x))],[L(j(x)); L(i(x))],1,nP,nR)); p = p(:); r = r(:);

  % what E falls by
  g = full(M(sub2ind(size(M),p,r)) - M(sub2ind(size(M),p,own(p))));
  [g,o] = sort(g,'descend'); p = p(o); r = r(o); n = nnz(g > 1e-9);
  first = accumarray([own(p(1:n)); r(1:n)],[1:n 1:n].',[nR 1],@min);
  k = find(first(own(p(1:n))) == (1:n).' & first(r(1:n)) == (1:n).');
  new = own; new(p(k)) = r(k); Ln = new(part);

  % a move stays where what is left of the region is one piece of minPixel pixels
  piece = conncomp(graph(i(Ln(i) == Ln(j)),j(Ln(i) == Ln(j)),[],N)).';
  ok = accumarray(Ln,piece,[nR 1],@min) == accumarray(Ln,piece,[nR 1],@max) & accumarray(Ln,1,[nR 1]) >= obj.minPixel;
  k = k(ok(own(p(k))));
  if isempty(k), break; end
  own(p(k)) = r(k); L = own(part);
end

end

function [L,nSplit] = splitRegions(L,a,b,c,i,j,s,J,gain,minPixel)
% regions split along an open boundary: the uncut pairs of a region that jump
% within 60 degree of its strongest pair pull their two pixels to opposite
% sides, by the gain of a unit of boundary. A minimal cut weighs this against
% the length it takes, and it stays where E falls and no piece is below minPixel

N = numel(L); nSplit = 0;
U = J ./ vecnorm(J,2,2); tried = false(size(i));

for round = 1:5

  [~,~,L] = unique(L); nR = max(L);
  r = find(L(i) == L(j) & gain >= 0 & ~tried);
  if isempty(r), break; end

  % sorted by jump the strongest pair of a region is written last
  [~,o] = sort(s(r)); r = r(o);
  seed = zeros(nR,1); seed(L(i(r))) = r;
  al = sum(U(r,:) .* U(seed(L(i(r))),:),2);
  r = r(abs(al) > 0.5); al = al(abs(al) > 0.5);
  src = [i(r(al > 0)); j(r(al < 0))]; snk = [j(r(al > 0)); i(r(al < 0))];
  pull = gain([r(al > 0); r(al < 0)]);

  % minimal cut within the regions
  in = find(L(a) == L(b));
  cap = max(c(in),1e-3);
  G = sparse([a(in); b(in); repmat(N+1,size(src)); snk],[b(in); a(in); src; repmat(N+2,size(snk))], ...
    [cap; cap; pull; pull],N+2,N+2);
  [~,~,side] = maxflow(digraph(G),N+1,N+2,'searchtrees');
  side = side(side <= N);

  % the pieces as regions
  Ln = L; Ln(side) = Ln(side) + nR;
  keep = Ln(i) == Ln(j);
  Ln = conncomp(graph(i(keep),j(keep),[],N)).';

  % what every split changes E by
  in = in(Ln(a(in)) ~= Ln(b(in)));
  sz = accumarray(Ln,1);
  ok = accumarray(L(a(in)),c(in),[nR 1]) < -1e-9 & accumarray(L,sz(Ln),[nR 1],@min) >= minPixel;
  tried(r(~ok(L(i(r))))) = true;
  L(ok(L)) = Ln(ok(L)) + nR;
  nSplit = nSplit + nnz(ok);

end

end

function t = removeSlope(t,sigma,d,e,h,i,k,nb,ps)
% subtract from every grid pair the slope its parallel pairs predict, large jumps hardly counting

K = size(nb,2)/2;
reg = [vecnorm(d - e(max(k,1),:),2,2) < h/8 & k > 0; false];
T = [t; 0 0 0]; W = [exp(-(vecnorm(t,2,2)/(3*sigma)).^4); 0] .* reg;
for kk = 1:K

  % the parallel pairs one line across, and how far they correlate with the pair
  edge = ps(:,kk); u = T(edge,:); side = 0*u; sideMass = 0*edge; cv = 0; vr = 0;
  for ll = setdiff(1:2*K,[kk kk+K])
    adj = edge(nb(:,ll)); v = T(adj,:); w = W(adj) .* reg(ps(:,ll));
    side = side + w.*v; sideMass = sideMass + w;
    cv = cv + sum(W(edge).*w.*sum(u.*v,2));
    vr = vr + sum(W(edge).*w.*(sum(u.^2,2) + sum(v.^2,2)))/2;
  end
  if cv <= 0, continue, end

  % their mean two pixels back and forth, the pair itself left out, shrunk by the correlation
  val = W(edge).*u + side; mass = W(edge) + sideMass; tot = sideMass; f = nb(:,kk); b = nb(:,kk+K);
  for n = [b b(b) f f(f)], side = side + val(n,:); tot = tot + mass(n); end
  on = find(k == kk & reg(1:end-1));
  t(on,:) = t(on,:) - side(i(on),:) ./ max(1,tot(i(on)) + vr/cv - 1);
end

end
