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
% the same way are summed up and placed on the pair in their middle. A pair
% on a ridge, where the orientation difference across three pairs of its
% grid line exceeds that across the three pairs on either side, counts with
% twice the excess added. A strong boundary that ends within a grain is
% continued along the ridge of the local misorientation to the next
% boundary where this lowers E, its length discounted by how far the ridge
% stands above the gradient on either side.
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

% misorientation vector of every pair in specimen coordinates, whatever symmetric equivalent a pixel stores
v = q(i) .* log(project2FundamentalRegion(inv(q(i)).*q(j),cs)); t = double(v.xyz);

% noise level of a pair, its squared length being chi square with three degrees of freedom
raw = vecnorm(t,2,2); sigma = max(median(raw)/sqrt(2*2.366),1e-5);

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
s = ridges(s,J,i,j,k,ps,sigma);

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
L = closeWalls(L,a,b,c,w(cl),i,j,raw,sigma,xy,h,e,d,k,obj);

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

  % minimal cut within the regions with a pair to pull apart
  pulled = false(nR,1); pulled(L(src)) = true;
  in = find(L(a) == L(b) & pulled(L(a)));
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

function s = ridges(s,J,i,j,k,ps,sigma)
% a pair on a ridge of its grid line gains twice the excess of the orientation difference across
% the three pairs centred at it over that across the three pairs on either side and three noise levels

P = numel(s); K = size(ps,2)/2; k1 = max(k,1);
nx = [ps(sub2ind(size(ps),j,k1)); P+1]; pv = [ps(sub2ind(size(ps),i,k1+K)); P+1];
nx([k == 0; false]) = P+1; pv([k == 0; false]) = P+1;
J = [J; nan(1,3)]; c = vecnorm(J + J(nx,:) + J(pv,:),2,2);
r = [max(c(1:P) - max(c(pv(pv(pv(1:P)))),c(nx(nx(nx(1:P))))) - 3*sigma,0); 0];

% only at a maximum along the line, on the largest jump of the three
n = nx(1:P); v = pv(1:P); sp = [s; 0];
s = s + 2*r(1:P) .* (r(1:P) >= r(n) & r(1:P) > r(v) & s >= max(sp(n),sp(v)));

end

function L = closeWalls(L,a,b,c,wc,i,j,raw,sigma,xy,h,e,d,k,obj)
% a chain of strong uncut pairs splits its region where a ridge of the misorientation continues
% both its ends to a boundary, its length discounted by how far the ridge stands above its banks

K = size(e,1)/2;
reg = k > 0 & vecnorm(d - e(max(k,1),:),2,2) < h/8;
core = find(reg & L(i) == L(j) & raw > max(2*obj.delta,6*sigma));
if numel(core) < 5 || ~ismember(K,[2 3]) || abs(abs(det(e(1:2,:)))/h^2 - sin(pi/K)) > 0.05, return, end
xy = (xy - xy(1,:))/h; basis = e(1:2,:)/h;

% the chains: unbranched with two ends and at least five pairs, the longest first
[p,q] = corners(xy,i(core),j(core),basis,K);
[~,~,v] = unique([L(i(core)) p; L(i(core)) q],'rows');
n = numel(core); G = graph(v(1:n),v(n+1:end));
comp = conncomp(G).'; deg = degree(G); group = comp(v(1:n));
cnt = accumarray(group,1);
ids = find(cnt >= 5 & accumarray(comp,deg == 1) == 2 & ~accumarray(comp,deg > 2));
[~,o] = sort(cnt(ids),'descend'); last = max(L);

% the pairs of every region, in which the pieces of its splits stay
L0 = L; within = @(x,y) accumarray(L(x(L(x) == L(y))),find(L(x) == L(y)),[last 1],@(k) {sort(k)});
bondsOf = within(i,j); sidesOf = within(a,b);

for id = ids(o).'
  chain = core(group == id); r = L(i(chain(1))); r0 = L0(i(chain(1)));
  if any(L(i(chain)) ~= r | L(j(chain)) ~= r), continue, end
  bonds = bondsOf{r0}; bonds = bonds(L(i(bonds)) == r & L(j(bonds)) == r);
  [nodes,~,uv] = unique([i(bonds); j(bonds)]); n = numel(bonds); N = numel(nodes);
  u = uv(1:n); v = uv(n+1:end); ind = zeros(size(L)); ind(nodes) = 1:N;
  z = sidesOf{r0}; z = z(L(a(z)) == r & L(b(z)) == r);
  f = ind(a(z)); t = ind(b(z)); cost = c(z); weight = wc(z);

  % local mean misorientation, twice averaged over the pairs of a pixel
  mass = accumarray([u; v],1,[N 1]); grad = raw(bonds);
  for pass = 1:2
    kam = accumarray([u; v],[grad; grad],[N 1]) ./ mass; grad = (kam(u) + kam(v))/2;
  end

  % trace from both ends of the chain along the dual grid, the ridge being cheap
  good = reg(bonds); ed = bonds(good); isCore = ismember(bonds,chain);
  [p,q] = corners(xy,i(ed),j(ed),basis,K);
  [vert,~,pq] = unique([p; q],'rows'); pos = vert*basis/6;
  n = numel(ed); p = pq(1:n); q = pq(n+1:end);
  wall = isCore(good); ends = accumarray([p(wall); q(wall)],1,[size(pos,1) 1]);
  tips = find(ends == 1);
  if numel(tips) ~= 2 || norm(pos(tips(1),:) - pos(tips(2),:)) < 3, continue, end
  border = accumarray([p; q],1,[size(pos,1) 1]) < 6-K;
  resistance = 1 ./ ((sigma + grad(good)).^2 .* (1 + min(raw(ed)/obj.delta,1)));
  mid = (pos(p(wall),:) + pos(q(wall),:))/2;
  blocked = ends ~= 0; cut = wall;
  for tip = tips.'
    [~,near] = sort(vecnorm(mid - pos(tip,:),2,2));
    [path,blocked,ok] = followRidge(p,q,pos,tip,pos(tip,:) - mean(mid(near(1:5),:),1),border,blocked,resistance);
    if ~ok, break, end
    cut(path) = true;
  end
  if ~ok, continue, end

  % the cut has to leave exactly two pieces of minPixel pixels
  keep = true(size(bonds)); keep(good) = ~cut;
  part = conncomp(graph(u(keep),v(keep),[],N)).';
  if max(part) ~= 2 || any((part(u) == part(v)) ~= keep), continue, end
  if min(accumarray(part,1)) < obj.minPixel, continue, end

  % a continuation of five pairs or more costs less where it stands above the gradient of its
  % banks, the net gain per length at most that of a sharp jump
  cut = part(f) ~= part(t); costs = cost(cut);
  cross = part(u) ~= part(v);
  if nnz(cross & ~isCore) >= 5
    flank = bankGradient(u,v,cross,kam); f = f(cut); t = t(cut); weight = weight(cut);
    ratio = min(1,max(8*sigma/sqrt(pi),flank(f) + flank(t)) ./ max(kam(f) + kam(t),eps));
    costs = max(-weight*(1/obj.share - 1),costs - weight.*(1 - ratio.^2));
  end
  if sum(costs) < -1e-9, last = last + 1; L(nodes(part == 2)) = last; end
end

end

function [p,q] = corners(xy,i,j,basis,K)
% the two dual vertices of a pair in sixths of a cell, square corners or triangle centroids
d = xy(j,:) - xy(i,:); m = (xy(i,:) + xy(j,:))/2; off = [-d(:,2) d(:,1)]/(2*sqrt(2*K-3));
p = round(6*((m + off)/basis)); q = round(6*((m - off)/basis));
end

function [path,blocked,ok] = followRidge(p,q,pos,here,tangent,border,blocked,resistance)
% the cheapest path to a five cell forward window, advanced halfway, until a boundary is reached
path = []; ok = false;
if norm(tangent) == 0, return, end
tangent = tangent/norm(tangent);
while ~border(here)
  off = pos - pos(here,:); rad = vecnorm(off,2,2); fwd = off*tangent.';
  av = ~blocked & fwd >= -1e-7 & rad <= 6; av(here) = true;
  ed = find(av(p) & av(q));
  if isempty(ed), return, end
  [nodes,~,pq] = unique([p(ed); q(ed)]); m = numel(ed);
  src = find(nodes == here); goal = find((rad(nodes) >= 5 | border(nodes)) & fwd(nodes) > 1e-7);
  if isempty(src) || isempty(goal), return, end
  pen = 1 + (1 - fwd./max(rad,eps)).^2;
  wt = resistance(ed) .* (pen(p(ed)) + pen(q(ed)))/2;
  from = [pq(1:m); pq(m+1:end)]; to = [pq(m+1:end); pq(1:m)]; wt = [wt; wt]; ed = [ed; ed];
  step = rad(nodes(from)) < 5 & ~border(nodes(from));
  net = digraph(from(step),to(step),table(wt(step),ed(step),'VariableNames',{'Weight','Bond'}),numel(nodes));
  [tree,dist] = shortestpathtree(net,src,'OutputForm','vector');
  [best,g] = min(dist(goal).' ./ max(rad(nodes(goal)),3*double(border(nodes(goal)))));
  if ~isfinite(best), return, end
  z = goal(g); dest = nodes(z); trail = z;
  while z ~= src, z = tree(z); trail = [z trail]; end %#ok<AGROW>
  tangent = tangent/2 + off(dest,:)/rad(dest); tangent = tangent/norm(tangent);
  if ~border(dest), trail = trail(1:1+ceil((numel(trail)-1)/2)); end
  path = [path; net.Edges.Bond(findedge(net,trail(1:end-1),trail(2:end)))]; %#ok<AGROW>
  here = nodes(trail(end)); blocked(nodes(trail)) = true;
end
ok = true;
end

function flank = bankGradient(u,v,cross,kam)
% the mean gradient three steps inside either bank, carried back to the cut
N = numel(kam); depth = repmat(4,N,1); depth([u(cross); v(cross)]) = 0;
for d = 0:2
  nx = depth(u) == d | depth(v) == d; ix = [u(nx); v(nx)]; depth(ix) = min(depth(ix),d+1);
end
flank = kam;
for d = 2:-1:0
  x = depth(u) == d & depth(v) == d+1; y = depth(v) == d & depth(u) == d+1;
  nr = [u(x); v(y)]; fr = [v(x); u(y)];
  mass = accumarray(nr,1,[N 1]); val = accumarray(nr,flank(fr),[N 1]);
  ix = mass > 0; flank(ix) = val(ix) ./ mass(ix);
end
end
