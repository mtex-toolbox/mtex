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
% Neighbours are the pixels within pixelStencil steps in both directions (16 offsets for 3).
% Between two children the boundary costs what it costs between the children in step 2, the
% length measured on the pixels and scaled to the length of their common boundary. Inside a child
% the boundary between the host and twin m costs, per unit of length,
% twinBoundaryCost(2) sqrt(pixelTrace^2 cos^2 phi + sin^2 phi), phi its angle to the trace of
% plane m, through the cut metric of the stencil (Boykov and Kolmogorov 2003), and off the trace
% half that next to a core of twin m, as in step 2; two twins cost twinBoundaryCost(2).
%
% Minimised by expansion moves, one minimal cut (Boykov-Kolmogorov) over all families per member, a
% move kept per family where E falls; a move to a member is tried again only on the families whose
% pixels changed since their last move to it, the others would give the same cut. Then once more
% with the support taken from the members carried by a tenth of the pixels of a child or more and
% the cores from the member most of its pixels carry (pixelRounds). On mtexdata martensite (274013
% child pixels, 3.3 million edges) 18 cuts, about 12 s, the pixel members of the Python prototype
% of the research reconstruction (pixel-step2/pixstep2.py) but on 2 pixels.
%
% Input
%  job   - @parentGrainReconstructor
%  model - energyModel
%  z     - region of every child grain
%  lab   - member of every child grain, 1 the host
%  S     - state of the second pass of minimizeTwins (U, D2, Q, H, e, on), which the lamella moves
%          leave as it is; the cores are taken from lab
%  k     - scale of the misfit
%
% Output
%  pm    - member of every pixel of job.ebsdPrior, 0 off the child grains of the families
%  info  - the grid (c, child per pixel), the pixel members on it (member), the child of every pixel
%          of job.ebsdPrior (child, 0 none), per round the families whose move was kept (moves) and
%          the cuts (cuts); for checks the pixels of the grid in the children (P), their unary
%          (u0) and per family the unary and boundary energy of the members of the children (Eu0, Eb0)
%
% Options
%  pixelSupport - price per pixel of a member without support (default 0.5)
%  pixelRounds  - (default 2)
%  pixelMisfit  - alpha (default 1)
%  pixelRadius  - (default 2)
%  pixelStencil - (default 3)
%  pixelTrace   - (default 1/8)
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
R = get_option(varargin,'pixelStencil',3);
epsT = get_option(varargin,'pixelTrace',1/8);
n = numel(z); nm = numel(model.members); nt = nm - 1; a = model.a;

% the grid: child of every pixel, 0 none
[eg,newId] = gridify(job.ebsdPrior);
gid = eg.grainId; gid(isnan(gid)) = 0; sz = size(gid);
loc = zeros(max(job.grains.id)+1,1); loc(model.id+1) = 1:n;
c = zeros(sz); s = gid > 0 & reshape(eg.phaseId,sz) == job.childPhaseId;
gi = job.mergeId(job.grainsPrior.id2ind(gid(s))); c(s) = loc(job.grains.id(gi)+1);
P = find(c > 0); np = numel(P); cp = c(P); rp = z(cp);
id = zeros(sz); id(P) = 1:np;

% misfit of every pixel to the members of its family, averaged over its child within rho
rot = eg.rotations(P); ok = ~isnan(rot.a);
D = nan(sz(1),sz(2),nm);
if alpha > 0 && any(ok)
  o = orientation(rot(ok),job.csChild); r = rp(ok); Pk = P(ok); d = zeros(numel(r),nm);
  for b = 1:50000:numel(r)
    x = b:min(b+49999,numel(r));
    for m = 1:nm, d(x,m) = angle(inv(o(x)) .* S.Q(sub2ind(size(S.Q),r(x),m+0*x(:))),model.p2c); end
  end
  for m = 1:nm, Dm = nan(sz); Dm(Pk) = d(:,m); D(:,:,m) = Dm; end
  D = smoothInChild(D,c,rho);
end
Dp = reshape(D,[],nm); Dp = Dp(P,:); has = ~isnan(Dp(:,1));
u0 = S.U(cp,:) ./ a(cp);
u0(has,:) = u0(has,:) + alpha * (model.f2(Dp(has,:),k) - model.f2(S.D2(cp(has),:),k));

% the neighbours: the primitive offsets of the stencil, both pixels in one family
[ox,oy] = meshgrid(0:R,-R:R); keep = (ox > 0 | oy > 0) & gcd(ox,oy) == 1; E = [ox(keep) oy(keep)];
wIso = cutWeights(E,0,1); wAn = zeros(180,size(E,1));
for t = 0:179, wAn(t+1,:) = cutWeights(E,t*degree,epsT); end
[py,px] = ind2sub(sz,P); ei = []; ej = []; kk = [];
for q = 1:size(E,1)
  qy = py + E(q,2); qx = px + E(q,1); in = qy >= 1 & qy <= sz(1) & qx >= 1 & qx <= sz(2);
  j = zeros(np,1); j(in) = id(sub2ind(sz,qy(in),qx(in))); in = j > 0; in(in) = rp(in) == rp(j(in));
  ei = [ei; find(in)]; ej = [ej; j(in)]; kk = [kk; repmat(q,nnz(in),1)]; %#ok<AGROW>
end
ci = cp(ei); cj = cp(ej); inside = ci == cj; re = rp(ei);

% between children: the pair of step 2, its pixel length scaled to the length of their boundary
pr = model.pairs(S.e,:); [pk,o] = sort(min(pr,[],2)*n + max(pr,[],2));
key = min(ci,cj)*n + max(ci,cj); [fd,at] = ismember(key,pk); pe = zeros(size(key)); pe(fd) = o(at(fd));
drop = ~inside & pe == 0; ei(drop) = []; ej(drop) = []; kk(drop) = []; ci(drop) = []; cj(drop) = [];
inside(drop) = []; re(drop) = []; pe(drop) = [];
b = ~inside; pixLen = accumarray(pe(b),wIso(kk(b)),[numel(S.e) 1]);
cal = ones(size(ei)); cal(b) = model.len(S.e(pe(b))) ./ max(pixLen(pe(b)),eps);

% the prices of host - twin t per edge: inside along the cut metric of the trace of plane t
v = reshape(S.H,[],1) * model.planes; tr = mod(atan2(v.x,-v.y),pi);
inc = hypot(v.x,v.y) >= sin(25*degree); ti = mod(round(tr/degree),180) + 1;
W = zeros(numel(ei),nt,'single'); onE = false(numel(ei),nt);
for t = 1:nt
  w = wIso(kk); a1 = inside & inc(re,t); w(a1) = wAn(sub2ind(size(wAn),ti(re(a1),t),kk(a1)));
  onE(b,t) = S.on(pe(b),t);
  W(:,t) = w .* cal .* model.twinCost(2 - onE(:,t)).';
end
TT = model.twinCost(2) * wIso(kk) .* cal;
i2 = model.pairs(S.e,1); j2 = model.pairs(S.e,2);
ring = ringOf(lab,i2,j2,n,nm); halfQ = ~onE & ring(cj,:); halfP = ~onE & ring(ci,:);

% expansion moves on all families at once, kept per family; a move to al is tried again only on the
% families whose labels changed since their last move to al, the others would give the same cut
L = lab(cp); nR = max(z); info.u0 = u0; info.P = P; eAll = (1:numel(ei)).';
info.Eb0 = accumarray(re,price(L(ei),L(ej),eAll),[nR 1]); info.Eu0 = accumarray(rp,u0(sub2ind([np nm],(1:np).',L)),[nR 1]);
info.moves = zeros(rounds,1); info.cuts = zeros(rounds,1); info.nodes = 0; A0 = false(n,nm);
A0(sub2ind([n nm],(1:n).',lab(:))) = true; Adj = sparse([i2; j2],[j2; i2],1,n,n);
for rd = 1:rounds
  A = A0 | (Adj * double(A0)) > 0;
  u = u0 + soft * ~A(cp,:);
  Ecur = accumarray(rp,u(sub2ind([np nm],(1:np).',L)),[nR 1]) + accumarray(re,price(L(ei),L(ej),eAll),[nR 1]);
  stamp = ones(nR,1); tried = zeros(nR,nm); clock = 1;
  for sweep = 1:5
    changed = false;
    for al = 1:nm
      clock = clock + 1; act = find(stamp > tried(:,al)); tried(act,al) = clock;
      if isempty(act), continue; end
      fam = false(nR,1); fam(act) = true; pp = find(fam(rp)); ee = find(fam(re));
      m = numel(pp); map = zeros(np,1); map(pp) = 1:m; ii = map(ei(ee)); jj = map(ej(ee));
      li = L(ei(ee)); lj = L(ej(ee)); fa = repmat(al,size(ee));
      Aq = price(li,lj,ee); B = price(li,fa,ee); C = price(fa,lj,ee);
      q = u(pp,al) - u(sub2ind([np nm],pp,L(pp))) + accumarray(ii,C - Aq,[m 1]) - accumarray(jj,C,[m 1]);
      w = max(B + C - Aq,0); sp = q > 0; sn = q < 0; pw = w > 0;
      G = digraph([repmat(m+1,nnz(sp),1); find(sn); ii(pw)],[find(sp); repmat(m+2,nnz(sn),1); jj(pw)],...
        [q(sp); -q(sn); w(pw)],m+2);
      [~,~,cs] = maxflow(G,m+1,m+2,'searchtrees'); info.cuts(rd) = info.cuts(rd) + 1; info.nodes = info.nodes + m;
      new = L; new(pp) = al; kp = cs(cs <= m); new(pp(kp)) = L(pp(kp));
      Enew = accumarray(rp(pp),u(sub2ind([np nm],pp,new(pp))),[nR 1]) + accumarray(re(ee),price(new(ei(ee)),new(ej(ee)),ee),[nR 1]);
      better = fam & Enew < Ecur - 1e-9;
      if any(better)
        mv = better(rp); L(mv) = new(mv); Ecur(better) = Enew(better); changed = true;
        stamp(better) = clock; info.moves(rd) = info.moves(rd) + nnz(better);
      end
    end
    if ~changed, break; end
  end
  % the next round: the support from the members on a tenth of the pixels of a child or more, the
  % cores from the member most of its pixels carry
  Wc = accumarray([cp L],1,[n nm]); e0 = sum(Wc,2) == 0; A0 = Wc >= 0.1 * sum(Wc,2);
  A0(e0,:) = false; A0(sub2ind([n nm],find(e0),lab(e0))) = true;
  [~,maj] = max(Wc,[],2); maj(e0) = lab(e0);
  ring = ringOf(maj,i2,j2,n,nm); halfQ = ~onE & ring(cj,:); halfP = ~onE & ring(ci,:);
end

pmGrid = zeros(sz); pmGrid(P) = L;
pm = pmGrid(newId(:)); pm(isnan(pm)) = 0;
info.c = c; info.member = pmGrid; info.np = np; info.edges = numel(ei);
cPrior = c(newId(:)); cPrior(isnan(cPrior)) = 0; info.child = cPrior;

  function pc = price(li,lj,ix)
    % the boundary cost of the edges ix on the members li, lj (the core halving of the current round)
    pc = zeros(size(li)); dif = li ~= lj;
    hh = find(dif & li == 1); xx = sub2ind(size(W),ix(hh),lj(hh)-1); pc(hh) = W(xx) .* (1 - 0.5*halfQ(xx));
    hh = find(dif & lj == 1); xx = sub2ind(size(W),ix(hh),li(hh)-1); pc(hh) = W(xx) .* (1 - 0.5*halfP(xx));
    hh = dif & li > 1 & lj > 1; pc(hh) = TT(ix(hh));
  end

end


function D = smoothInChild(D,c,rho)
% the mean of D over the pixels of the same child within the radius rho that carry a value

[sy,sx,nm] = size(D); acc = zeros(size(D)); cnt = zeros(sy,sx);
for dy = -rho:rho
  for dx = -rho:rho
    if dx^2 + dy^2 > rho^2, continue; end
    ys = max(1,1-dy):min(sy,sy-dy); xs = max(1,1-dx):min(sx,sx-dx);
    same = c(ys,xs) == c(ys+dy,xs+dx) & c(ys,xs) > 0 & ~isnan(D(ys+dy,xs+dx,1));
    for m = 1:nm
      Dm = D(ys+dy,xs+dx,m); Dm(~same) = 0; acc(ys,xs,m) = acc(ys,xs,m) + Dm;
    end
    cnt(ys,xs) = cnt(ys,xs) + same;
  end
end
D = acc ./ cnt; D(repmat(cnt == 0,1,1,nm)) = NaN;

end


function w = cutWeights(E,t,epsT)
% edge weights of the stencil E whose cut prices a boundary of tangent angle phi to t at
% sqrt(epsT^2 cos^2 + sin^2) per unit length: sum_e w_e |nu.e| = target, by non-negative least
% squares on the relative error over 720 directions

phi = (0:719).'/720*pi; nu = [-sin(phi) cos(phi)];
target = sqrt((epsT*cos(phi - t)).^2 + sin(phi - t).^2);
w = lsqnonneg(abs(nu * E.') ./ target,ones(720,1));

end


function ring = ringOf(lab,i,j,n,nm)
% the children in or next to a core, three children or more connected on one twin, by twin

s = lab(i) == lab(j) & lab(i) > 1; cc = conncomp(graph(i(s),j(s),[],n)).'; cnt = accumarray(cc,1);
core = lab > 1 & cnt(cc) >= 3; ring = false(n,nm-1);
ring(sub2ind(size(ring),find(core),lab(core)-1)) = true;
x = core(i); ring(sub2ind(size(ring),j(x),lab(i(x))-1)) = true;
x = core(j); ring(sub2ind(size(ring),i(x),lab(j(x))-1)) = true;

end
