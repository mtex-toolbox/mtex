function [pm,info] = minimizePixels(job,model,z,lab,S,k,varargin)
% step 2 of calcParentFromEnergy at pixel level, from the members of the child grains
%
% Every pixel of the child grains of a family takes a member of the family, the host or one of its
% twins, by minimising
%
%   E = sum_p u_p(x_p) + sum_pq w_pq V(x_p,x_q)
%
% The unary is the cost of the pixel's child on that member in the second pass of step 2 per pixel,
% u_p(m) = U_im / a_i + alpha (f(d_pm) - f(d_im)), with d_pm the misfit of the pixel to the member,
% averaged over the pixels of its child within pixelRadius, and a member that neither the pixel's
% child nor a neighbouring child of its family carries costs pixelSupport more per pixel.
% The pixels of a retained parent grain are pixels of the graph too, at the cost of their grain per
% pixel, which keeps them on its member.
% Neighbours are the pixels within pixelStencil steps of the square or hexagonal lattice (16 offsets
% for 3 on the square, 18 for 4 on the hexagonal lattice).
% The boundary between the host and twin m costs, per unit of length,
% twinBoundaryCost(2) sqrt(e^2 cos^2 phi + sin^2 phi), phi its angle to the trace of plane m, through
% the cut metric of the stencil (Boykov and Kolmogorov 2003), e = pixelTrace, between two children
% with the length measured on the pixels scaled to the length of their common boundary; off the
% trace of their boundary in step 2 it costs half next to a core of twin m, as in step 2; two twins
% cost twinBoundaryCost(2).
%
% Minimised by expansion moves, a minimal cut (Boykov-Kolmogorov) per family and member, the move
% kept where E of the family falls; a move to a member is tried again only on the families whose
% pixels changed since their last move to it, the others would give the same cut. Then once more
% with the support taken from the members carried by a tenth of the pixels of a child or more and
% the cores from the member most of its pixels carry (pixelRounds).
%
% Last, a twin island, a connected set of pixels on one twin that touches neither another family nor
% a retained parent grain on its member, costs pixelIsland lambda s, s the square root of the median
% child area: one by one, an island goes to the member most of its neighbours carry where E_px rises
% by less.
%
% Input
%  job   - @parentGrainReconstructor
%  model - energyModel
%  z     - region of every child grain
%  lab   - member of every child grain, 1 the host
%  S     - state of the second pass of minimizeTwins (U, D2, Q, H, e, on), which the lamella moves
%          leave as it is, the members Q and the hosts H by child; the cores are taken from lab
%  k     - scale of the misfit
%
% Output
%  pm    - member of every pixel of job.ebsdPrior, 0 off the grains of the families
%  info  - the grid in lattice coordinates (c, child or retained grain per pixel), the pixel members
%          on it (member), the child of every pixel of job.ebsdPrior (child, 0 none), per round the
%          families whose move was kept (moves) and the cuts (cuts); for checks the pixels of the
%          grid in the children (P), their unary (u0) and per family the unary and boundary energy
%          of the members of the children (Eu0, Eb0)
%
% Options
%  pixelSupport - price per pixel of a member without support (default 0.5)
%  pixelRounds  - (default 2)
%  pixelMisfit  - alpha (default 1)
%  pixelRadius  - (default 2)
%  pixelStencil - (default 3, on a hexagonal grid 4)
%  pixelTrace   - (default 1/8)
%  pixelIsland  - (default 2)
%  pixelCore    - discount next to a core of the twin (default 0.5)
%
% References
%
% * Y. Boykov, V. Kolmogorov, Computing geodesics and minimal surfaces via graph cuts, ICCV 2003.
% * Y. Boykov, O. Veksler, R. Zabih, Fast approximate energy minimization via graph cuts, IEEE
% Transactions on Pattern Analysis and Machine Intelligence 23 (2001), 1222-1239.
%

soft = get_option(varargin,'pixelSupport',0.5);
rounds = get_option(varargin,'pixelRounds',2);
alpha = get_option(varargin,'pixelMisfit',1);
rho = get_option(varargin,'pixelRadius',2);
epsT = get_option(varargin,'pixelTrace',1/8);
core = get_option(varargin,'pixelCore',0);
gamma = get_option(varargin,'pixelIsland',0) * model.twinCost(2) * sqrt(median(model.a(1:model.nChild)));
n = numel(z); nm = numel(model.members); a = model.a;

% the grid: child or retained parent grain of every pixel, 0 none
[eg,newId] = gridify(job.ebsdPrior,'columnMajor');
[ax,sz,B,t0] = latticeGrid(eg); src = zeros(sz); src(ax) = 1:numel(ax);
R = get_option(varargin,'pixelStencil',3 + isa(eg,'EBSDhex'));
gid = zeros(sz); gid(ax) = eg.grainId; gid(isnan(gid)) = 0;
phase = zeros(sz); phase(ax) = eg.phaseId;
loc = zeros(max(job.grains.id)+1,1); loc(model.id+1) = 1:n;
c = zeros(sz); s = gid > 0 & ismember(phase,[job.childPhaseId job.parentPhaseId]);
gi = job.mergeId(job.grainsPrior.id2ind(gid(s))); c(s) = loc(job.grains.id(gi)+1);
P = find(c > 0); np = numel(P); cp = c(P); rp = z(cp);
id = zeros(sz); id(P) = 1:np;

% misfit of every pixel to the members of its family, averaged over its child within rho
rot = eg.rotations(src(P)); ok = ~isnan(rot.a) & cp <= model.nChild;
u0 = S.U(cp,:) ./ a(cp);
if alpha > 0 && any(ok)
  o = orientation(rot(ok),job.csChild); r = cp(ok); Pk = P(ok); d = zeros(numel(r),nm);
  for b = 1:2000:numel(r)
    x = b:min(b+1999,numel(r));
    childInv = inv(o(x));
    for m = 1:nm
      d(x,m) = angle(childInv .* S.Q(r(x),m),model.p2c);
    end
  end
  D = nan(prod(sz),nm);
  D(Pk,:) = d;
  D = smoothInChild(reshape(D,[sz nm]),c,rho,B);
  D = reshape(D,[],nm);
  has = ~isnan(D(P,1));
  u0(has,:) = u0(has,:) + alpha * (model.f2(D(P(has),:),k,cp(has)) - model.f2(S.D2(cp(has),:),k,cp(has)));
end

% edges of the pixel graph and the prices shared by equal stencil steps between the same children
[ei,ej,edgeType,prices,steps] = pixelEdges(B,t0,id,cp,z,model,S,R,epsT);
[re,o] = sort(rp(ei)); ei = ei(o); ej = ej(o); edgeType = edgeType(o);
i2 = model.pairs(S.e,1); j2 = model.pairs(S.e,2);
W = corePrices(lab);
nt = nm - 1; code = (2*nt + 1) * ~eye(nm); code(1,2:nm) = 1:nt; code(2:nm,1) = nt + (1:nt);

% expansion moves family by family; a move to al is tried again only on the families whose labels
% changed since their last move to al, the others would give the same cut
L = lab(cp); nR = max(z); info.u0 = u0; info.P = P;
info.Eb0 = accumarray(re,price(L(ei),L(ej),edgeType),[nR 1]); info.Eu0 = accumarray(rp,u0(sub2ind([np nm],(1:np).',L)),[nR 1]);
boundary = info.Eb0;
nonnegative = all(model.twinCost >= 0);
info.moves = zeros(rounds,1); info.cuts = zeros(rounds,1); info.nodes = 0; A0 = false(n,nm);
A0(sub2ind([n nm],(1:n).',lab(:))) = true; Adj = sparse([i2; j2],[j2; i2],1,n,n);
for rd = 1:rounds
  A = A0 | (Adj * double(A0)) > 0;
  u = u0 + soft * ~A(cp,:);
  unary = u(sub2ind([np nm],(1:np).',L));
  Ecur = accumarray(rp,unary,[nR 1]) + boundary;
  stamp = ones(nR,1); tried = zeros(nR,nm); clock = 1;
  for sweep = 1:5
    changed = false;
    for al = 1:nm
      clock = clock + 1;
      fam = stamp > tried(:,al);
      tried(fam,al) = clock;
      if ~any(fam), continue; end

      % a family at its unary lower bound cannot gain from this expansion
      if nonnegative
        lower = accumarray(rp,min(unary,u(:,al)),[nR 1]);
        fam = fam & lower < Ecur - 1e-9;
      end
      if ~any(fam), continue; end
      [mv,better,Enew] = expansionMove(al,fam,L,unary,u,rp,re,ei,ej,edgeType,W,code,Ecur);
      info.cuts(rd) = info.cuts(rd) + 1; info.nodes = info.nodes + nnz(fam(rp));
      if any(better)
        L(mv) = al; unary(mv) = u(mv,al);
        Ecur(better) = Enew(better); changed = true;
        stamp(better) = clock; info.moves(rd) = info.moves(rd) + nnz(better);
      end
    end
    if ~changed, break; end
  end
  if rd == rounds, break; end

  % update the support and cores from the pixel members of each child
  Wc = accumarray([cp L],1,[n nm]); e0 = sum(Wc,2) == 0; A0 = Wc >= 0.1 * sum(Wc,2);
  A0(e0,:) = false; A0(sub2ind([n nm],find(e0),lab(e0))) = true;
  [~,maj] = max(Wc,[],2); maj(e0) = lab(e0);
  W = corePrices(maj);
  boundary = accumarray(re,price(L(ei),L(ej),edgeType),[nR 1]);
end

if gamma > 0
  % twin islands: connected pixels on one twin, touching no other family and no retained grain on that twin
  [py,px] = ind2sub(sz,P); out = cp > model.nChild; I = []; J = [];
  for d = [steps; -steps].'
    y = py + d(2); x = px + d(1); v = find(y >= 1 & y <= sz(1) & x >= 1 & x <= sz(2)); g = sub2ind(sz,y(v),x(v));
    q = id(g); h = q > 0 & L(v) > 1; h(h) = L(v(h)) == L(q(h)) & rp(v(h)) == rp(q(h)); I = [I; v(h)]; J = [J; q(h)]; %#ok<AGROW>
    nb = c(g); h = nb > 0; out(v(h)) = out(v(h)) | z(nb(h)) ~= rp(v(h));
  end
  cc = conncomp(graph(I,J,[],np)).'; cc(L == 1) = 0;
  first = [0; cumsum(accumarray(cc + 1,1))]; anchored = accumarray(cc + 1,out) > 0 | diff(first) == 0;
  [ix,o] = sort([ei; ej]); eid = [1:numel(ei) 1:numel(ei)].'; eid = eid(o); ptr = [0; cumsum(accumarray(ix,1,[np 1]))];
  [~,o] = sort(cc); inS = false(np,1);
  for k = reshape(find(~anchored(2:end)),1,[])
    S = o(first(k+1)+1:first(k+2)); inS(S) = true; cnt = ptr(S+1) - ptr(S);
    e = unique(eid(repelem(ptr(S),cnt) + (1:sum(cnt)).' - repelem(cumsum([0; cnt(1:end-1)]),cnt)));
    ia = inS(ei(e)); ib = inS(ej(e));
    m0 = mode([L([ej(e(ia & ~ib)); ei(e(ib & ~ia))]); 1]);
    li = L(ei(e)); lj = L(ej(e)); li(ia) = m0; lj(ib) = m0;
    dE = sum(u(sub2ind([np nm],S,repmat(m0,size(S)))) - u(sub2ind([np nm],S,L(S)))) + ...
      sum(price(li,lj,edgeType(e)) - price(L(ei(e)),L(ej(e)),edgeType(e)));
    if dE < gamma, L(S) = m0; end
    inS(S) = false;
  end
end

pmGrid = zeros(sz); pmGrid(P) = L;
pm = pmGrid(ax(newId(:)));
info.c = c; info.member = pmGrid; info.np = np; info.edges = numel(ei);
info.child = c(ax(newId(:)));

  function W = corePrices(members)
    % the price of every edge type, the columns of code(li,lj): none, host to twin, twin to host, twin to twin
    ring = twinCoreNeighbours(members,i2,j2,nm);
    left = prices.hostTwin .* (1 - core*(~prices.on & ring(prices.children(:,1),:)));
    right = prices.hostTwin .* (1 - core*(~prices.on & ring(prices.children(:,2),:)));
    W = [zeros(size(prices.twinTwin)) double(right) double(left) prices.twinTwin];
  end

  function pc = price(li,lj,t)
    pc = W(t + size(W,1) * code(li + nm*(lj - 1)));
  end

end

function [ei,ej,edgeType,prices,steps] = pixelEdges(B,t0,id,cp,z,model,S,R,epsT)
% an edge type is one stencil offset and one ordered pair of children, steps the offsets to the nearest neighbours

% primitive offsets within R steps, on the hexagonal lattice also along its third axis
[ox,oy] = meshgrid(0:R,-R:R);
use = (ox > 0 | oy > 0) & gcd(ox,oy) == 1 & abs(ox + sign(B(2,1))*oy) <= R;
offset = [ox(use) oy(use)]; E = offset * B; A = abs(det(B));
steps = offset(abs(vecnorm(E,2,2) - norm(B(1,:))) < 1e-6,:);
wIso = A * cutWeights(E,0,1);

% pairs within a family in both directions, including each child with itself
n = numel(z); child = (1:n).'; pairs = model.pairs(S.e,:);
children = [child child; pairs; fliplr(pairs)];
pairId = sparse(children(:,1),children(:,2),1:size(children,1),n,n);
edges = cell(size(offset,1),1); types = edges; nTypes = 0;
[ny,nx] = size(id);
for q = 1:size(offset,1)
  dx = offset(q,1); dy = offset(q,2);
  x = 1:nx-dx; y = max(1,1-dy):min(ny,ny-dy);
  i = id(y,x); j = id(y+dy,x+dx); use = i > 0 & j > 0;
  i = i(use); j = j(use);
  pair = full(pairId(sub2ind([n n],cp(i),cp(j))));
  use = pair > 0;
  [types{q},~,t] = unique(reshape(pair(use),[],1));
  edges{q} = [reshape(i(use),[],1) reshape(j(use),[],1) nTypes+t(:)];
  nTypes = nTypes + numel(types{q});
end
edges = vertcat(edges{:});
ei = edges(:,1); ej = edges(:,2); edgeType = edges(:,3);
q = repelem((1:size(offset,1)).',cellfun(@numel,types));
pair = vertcat(types{:});
prices.children = children(pair,:);

% match the total pixel edge length between children to their measured boundary
inside = pair <= n;
boundary = [zeros(n,1); (1:numel(S.e)).'; (1:numel(S.e)).'];
b = boundary(pair);
cross = ~inside(edgeType);
pixLen = accumarray(b(edgeType(cross)),wIso(q(edgeType(cross))),[numel(S.e) 1]);
cal = ones(size(pair));
cal(~inside) = model.len(S.e(b(~inside))) ./ max(pixLen(b(~inside)),eps);

% trace discounts apply within children and on measured inter-child boundaries
v = S.H(:) * model.planes;
trace = mod(atan2(v.x,-v.y),pi) - t0;
angleId = mod(round(trace/degree),180) + 1;
inclined = hypot(v.x,v.y) >= sin(25*degree);
wAn = zeros(180,size(offset,1));
for t = reshape(unique(angleId(inclined)),1,[])
  wAn(t,:) = A * cutWeights(E,(t-1)*degree,epsT);
end
family = prices.children(:,1); nt = numel(model.planes);
prices.hostTwin = zeros(nTypes,nt,'single');
prices.on = false(nTypes,nt);
for t = 1:nt
  w = wIso(q);
  use = inclined(family,t);
  w(use) = wAn(sub2ind(size(wAn),angleId(family(use),t),q(use)));
  prices.on(~inside,t) = S.on(b(~inside),t);
  prices.hostTwin(:,t) = w .* cal .* model.twinCost(2);
end
prices.twinTwin = model.twinCost(2) * wIso(q) .* cal;
end

function D = smoothInChild(D,c,rho,B)
% the mean of D over the pixels of the same child within rho steps of the lattice B that carry a value

[sy,sx,nm] = size(D); acc = zeros(size(D)); cnt = zeros(sy,sx); G = B * B.' / sum(B(1,:).^2);
for dy = -2*rho:2*rho
  for dx = -2*rho:2*rho
    if [dx dy] * G * [dx; dy] > rho^2 + 1e-6, continue; end
    ys = max(1,1-dy):min(sy,sy-dy); xs = max(1,1-dx):min(sx,sx-dx);
    same = c(ys,xs) == c(ys+dy,xs+dx) & c(ys,xs) > 0 & ~isnan(D(ys+dy,xs+dx,1));
    for m = 1:nm
      Dm = D(ys+dy,xs+dx,m); Dm(~same) = 0; acc(ys,xs,m) = acc(ys,xs,m) + Dm;
    end
    cnt(ys,xs) = cnt(ys,xs) + same;
  end
end
D = acc ./ cnt;

end


function [ax,sz,B,t0] = latticeGrid(eg)
% the cells of the grid on an array of their lattice coordinates, and the lattice basis in units of
% dPos turned by -t0, so that its first vector runs along the first axis

[r,c] = ind2sub(size(eg),(1:length(eg)).');
if isa(eg,'EBSDhex'), [lx,~,lz] = eg.hex2cube(r,c); else, lx = c - 1; lz = r - 1; end
X = [lx lz ones(size(lx))] \ [eg.pos.x(:) eg.pos.y(:)];
B = round(X(1:2,:) / eg.dPos * 1e9) / 1e9; t0 = atan2(B(1,2),B(1,1));
B = round(B * [cos(t0) -sin(t0); sin(t0) cos(t0)] * 1e9) / 1e9;
lx = lx - min(lx) + 1; lz = lz - min(lz) + 1;
sz = [max(lz) max(lx)]; ax = sub2ind(sz,lz,lx);

end


function w = cutWeights(E,t,epsT)
% edge weights of the stencil E whose cut prices a boundary of tangent angle phi to t at
% sqrt(epsT^2 cos^2 + sin^2) per unit length: sum_e w_e |nu.e| = target, by non-negative least
% squares on the relative error over 720 directions

phi = (0:719).'/720*pi; nu = [-sin(phi) cos(phi)];
target = sqrt((epsT*cos(phi - t)).^2 + sin(phi - t).^2);
w = lsqnonneg(abs(nu * E.') ./ target,ones(720,1));

end
