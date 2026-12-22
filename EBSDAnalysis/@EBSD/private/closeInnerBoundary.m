function [A_Db,I_DG] = closeInnerBoundary(V,F,I_FD,A_Db,I_DG,ebsd,fMin,minPixel)
% close the inner boundaries that stop inside a grain
%
% An inner boundary that ends inside a grain is continued along the cell
% edges by the cheapest path to another boundary, where an edge is the
% cheaper the shorter it is, the more its misorientation exceeds that of
% the edges next to it and the closer it keeps to the direction of the
% boundary. The parts of a grain separated this way remain separate grains
% if their common boundary reaches the share fMin, an inner boundary
% counting in full and a closing edge by that excess, relative to the
% smallest misorientation of an inner boundary. A part below minPixel
% cells joins a neighbouring part first, and the end that cut it off is
% continued to the boundary after the next.
%
% Input
%  V, F  - vertices and faces of the decomposition
%  I_FD  - incidence matrix faces x cells
%  A_Db  - adjacency matrix of the cells with a boundary in between
%  I_DG  - incidence matrix cells x grains
%  fMin  - least share of the boundary between two grains
%  minPixel - least number of cells of a grain
%
% Output
%  A_Db, I_DG - with the closed boundaries and the grains they separate

maxGap  = 12;   % largest cost of a path, in straight edges without misorientation
minLoop = 20;   % a path returns to its own boundary only this many edges away
cMin    = 0.2;  % least cost of an edge, relative to one without misorientation
nDir    = 6;    % boundary edges that give the direction of an end

nV = size(V,1); nD = size(I_DG,1);
grainId = full(I_DG * (1:size(I_DG,2)).');
phaseId = ebsd.phaseId(:);

% the two cells of every face, the second is 0 at the outer boundary
[d,f] = find(I_FD.');
c = zeros(size(I_FD,1),2);
c(sub2ind(size(c),f,1 + [false; f(2:end) == f(1:end-1)])) = d;

% faces within an indexed grain are either inner boundary or free
g = zeros(size(c)); g(c > 0) = grainId(c(c > 0));
ph = zeros(size(c,1),1); ph(c(:,1) > 0) = phaseId(c(c(:,1) > 0,1));
inGrain = c(:,2) > 0 & g(:,1) == g(:,2) & g(:,1) > 0 & ph > 1;
isWall = false(size(inGrain));
k = find(inGrain);
isWall(k) = full(A_Db(sub2ind([nD nD],c(k,1),c(k,2))));
isFree = inGrain & ~isWall;
isBnd  = isWall | (c(:,1) > 0 & g(:,1) ~= g(:,2));

% misorientation angle relative to the smallest one of an inner boundary of the phase
rel = zeros(size(inGrain));
rot = ebsd.rotations;
for p = ebsd.indexedPhasesId
  k = find(inGrain & ph == p);
  if ~any(isWall(k)), continue; end
  cs = ebsd.CSList(p);
  om = angle(orientation(rot(c(k,1)),cs),orientation(rot(c(k,2)),cs));
  rel(k) = om ./ max(min(om(isWall(k))),eps);
end

rel = min(rel,1); rel(isBnd) = 1;

% the faces of the cells at a free face
k = find(isFree); nF = size(F,1);
use = false(nD,1); use(c(k,:)) = true;
cs = c(c > 0); fs = repmat((1:nF).',1,2); fs = fs(c > 0);
[cs,o] = sort(cs(use(cs))); fs = fs(use(c(c > 0))); fs = fs(o);
n = accumarray(cs,1,[nD 1]); first = cumsum([0;n(1:end-1)]);
CF = zeros(nD,max(n));
CF(sub2ind(size(CF),cs,(1:numel(cs)).' - first(cs))) = fs;

% ridge: a free face counts by what its misorientation has above the faces opposite to it in its
% two cells, the farthest ones without a common vertex; cells taken by their number of faces
mid = (V(F(:,1),:) + V(F(:,2),:))/2;
opp = nan(numel(k),2);
for j = 1:2
  for w = reshape(unique(n(c(k,j))),1,[])
    r = find(n(c(k,j)) == w); kr = k(r); cand = CF(c(kr,j),1:w);
    Fc = reshape(F(cand,:),[],w,2);
    d = reshape(vecnorm(mid(cand,:) - repmat(mid(kr,:),w,1),2,2),[],w);
    d(any(Fc == F(kr,1),3) | any(Fc == F(kr,2),3)) = -1;
    [d,i] = max(d,[],2); i = cand(sub2ind(size(cand),(1:numel(kr)).',i));
    opp(r(d > 0),j) = rel(i(d > 0));
  end
end
opp = mean(opp,2,'omitnan'); opp(isnan(opp)) = 0;
rel(k) = max(rel(k) - opp,0);

len  = vecnorm(V(F(:,1),:) - V(F(:,2),:),2,2);
cost = len ./ median(len(inGrain)) .* max((1 - rel).^2,cMin);

deg  = accumarray(reshape(F(isBnd,:),[],1),1,[nV 1]);
ends = find(deg == 1);
if isempty(ends), return; end

% the free faces at every vertex
k = find(isFree);
src = [F(k,1);F(k,2)]; dst = [F(k,2);F(k,1)]; fid = [k;k];
[src,o] = sort(src); dst = dst(o); fid = fid(o);
ptr = cumsum([1;accumarray(src,1,[nV 1])]);
edgeDir = V(dst,:) - V(src,:); edgeDir = edgeDir ./ vecnorm(edgeDir,2,2);

% the boundary an end regards as its own
A = sparse(F(isBnd,1),F(isBnd,2),1,nV,nV); A = A + A.';

% the direction in which every end leaves its boundary, back to the next junction at most
cur = ends; last = zeros(size(ends));
for it = 1:nDir
  nxt = A(cur,:) * (1:nV).' - last;
  go = deg(cur) <= 2 & nxt > 0;
  last(go) = cur(go); cur(go) = nxt(go);
end
endDir = V(ends,:) - V(cur,:); endDir = endDir ./ max(vecnorm(endDir,2,2),eps);

isClosed = false(size(inGrain));
while ~isempty(ends)
  nE = numel(ends);

  % the own boundary close by is no target
  R = sparse(ends,1:nE,1,nV,nE);
  for it = 1:minLoop, R = spones(R + A*R); end

  % the cheapest paths from all ends at once: states (vertex, end) with
  % their cost, relaxed along the free faces until nothing improves
  sv = ends; se = (1:nE).';
  dist = zeros(nE,1); via = zeros(nE,1); prev = zeros(nE,1);
  state = sparse(ends,1:nE,1:nE,nV,nE);
  best = inf(nE,1);                   % cheapest target of every end so far
  front = (1:nE).';
  while ~isempty(front)
    v = sv(front);
    n = ptr(v+1) - ptr(v);
    rep = reshape(repelem((1:numel(front)).',n),[],1);
    e = ptr(v(rep)) + (1:numel(rep)).' - reshape(repelem(cumsum([0;n(1:end-1)]),n),[],1) - 1;
    % an edge against the direction of its end costs up to three times as much
    nDist = dist(front(rep)) + cost(fid(e)) .* (2 - sum(edgeDir(e,:) .* endDir(se(front(rep)),:),2));
    ok = nDist <= min(maxGap,best(se(front(rep))));
    if ~any(ok), break; end
    e = e(ok); nPrev = front(rep(ok)); nDist = nDist(ok);
    nKey = dst(e) + (se(nPrev)-1) * nV;

    % the best new state per key, kept where it beats the known one
    [~,o] = sortrows([nKey nDist]);
    o = o([true; diff(nKey(o)) > 0]);
    nKey = nKey(o); nDist = nDist(o); nVia = fid(e(o)); nPrev = nPrev(o);
    w = dst(e(o)); en = se(nPrev);
    pos = reshape(full(state(nKey)),[],1);
    known = pos > 0;
    better = known; better(known) = nDist(known) < dist(pos(known)) - 1e-12;
    dist(pos(better)) = nDist(better); via(pos(better)) = nVia(better); prev(pos(better)) = nPrev(better);
    new = find(~known); pos(new) = numel(sv) + (1:numel(new)).';
    state = state + sparse(w(new),en(new),pos(new),nV,nE);
    sv = [sv; w(new)]; se = [se; en(new)]; dist = [dist; nDist(new)]; %#ok<AGROW>
    via = [via; nVia(new)]; prev = [prev; nPrev(new)]; %#ok<AGROW>

    % a path stops at the first boundary it meets, a target bounds the search of its end
    upd = better | ~known;
    k = find(upd & deg(w) > 0); k = reshape(k(~full(R(nKey(k)))),[],1);
    best = min(best,accumarray(en(k),nDist(k),[nE 1],@min,inf));
    front = pos(upd & deg(w) == 0);
  end

  % the cheapest target of every end, and the new faces on the path to it
  t = find(deg(sv) > 0 & ~reshape(full(R(sv + (se-1)*nV)),[],1));
  [~,o] = sortrows([se(t) dist(t)]);
  t = t(o); t = t(diff([0; se(t)]) > 0);
  pf = zeros(0,1); pe = pf;
  while ~isempty(t)
    pf = [pf; via(t)]; pe = [pe; se(t)]; %#ok<AGROW>
    t = prev(t); t = t(via(t) > 0);
  end
  k = ~isClosed(pf); pf = pf(k); pe = pe(k);
  isClosed(pf) = true;

  % the parts of the grains the closed boundaries separate
  k = isFree & ~isClosed;
  part = conncomp(graph(c(k,1),c(k,2),[],nD)).';

  % an end that cuts off less than minPixel cells takes this boundary for
  % its own and searches again
  sz = accumarray(part,1);
  k = any(reshape(sz(part(c(pf,:))),[],2) < minPixel,2);
  A = A + sparse(F(pf(k),[1 2]),F(pf(k),[2 1]),1,nV,nV);
  endDir = endDir(unique(pe(k)),:); ends = ends(unique(pe(k)));
end

% the parts below minPixel join a neighbour, then parts are joined across
% a boundary of too little inner boundary, the boundary of the smallest
% share first, mutually best parts and those that chose one of them at a time
k = find(isWall | isClosed);
root = (1:nD).';
while true
  ab = sort(reshape(root(part(c(k,:))),[],2),2);
  k = k(ab(:,1) ~= ab(:,2),1); ab = ab(ab(:,1) ~= ab(:,2),:);
  [u,~,iu] = unique(ab,'rows');
  L = accumarray(iu,len(k)); f = accumarray(iu,len(k) .* max(isWall(k),rel(k))) ./ L;
  sel = accumarray(root(part),1,[nD 1]) < minPixel;
  cand = any(reshape(sel(u),[],2),2);
  if ~any(cand), cand = f < fMin; sel(:) = true; end
  [~,o] = sortrows([f -L]); o = o(cand(o));
  if isempty(o), break; end

  % the best boundary of every part
  reg = reshape(u(o,:).',[],1); oth = reshape(fliplr(u(o,:)).',[],1);
  oth = oth(sel(reg)); reg = reg(sel(reg));
  [reg,first] = unique(reg,'stable');
  best = zeros(nD,1); best(reg) = oth(first);
  mutual = false(nD,1); mutual(reg) = best(best(reg)) == reg;
  join = reg(mutual(reg) | mutual(best(reg)) | ~best(best(reg)));
  tgt = best(join); tgt(mutual(join)) = min(join(mutual(join)),tgt(mutual(join)));
  o = ~mutual(join) & mutual(tgt); tgt(o) = min(tgt(o),best(tgt(o)));
  m = (1:nD).'; m(join) = tgt;
  root = m(root);
end

% the new grains: the parts of the indexed grains, every other grain as it is
[~,~,newId] = unique([grainId root(part) .* (phaseId > 1 & grainId > 0)],'rows');
has = grainId > 0;
[~,~,newId(has)] = unique(newId(has));
I_DG = sparse(find(has),newId(has),1,nD,max(newId(has)));

% the closed faces between two grains are boundary
k = find(isClosed);
k = k(root(part(c(k,1))) ~= root(part(c(k,2))));
A_Db = A_Db | sparse([c(k,1);c(k,2)],[c(k,2);c(k,1)],true,nD,nD);

end
