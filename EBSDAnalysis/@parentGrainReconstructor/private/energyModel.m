function model = energyModel(job,varargin)
% the child grains, their neighbours and the energies E1 and E2 of calcParentFromEnergy
%
% Syntax
%   model = energyModel(job,'freeZone',2*degree,'cap',7*degree,'boundaryCost',8)
%
% Output
%  model.id         - grain ids of the nodes: the child grains of job.grains, then the retained
%                     parent grains
%  model.nChild     - number of child grains among the nodes
%  model.ori        - mean orientations of the child grains
%  model.oriParent  - mean orientations of the retained parent grains
%  model.a          - areas of the nodes in pixels
%  model.cand       - their candidate parent orientations, one column per parent variant, for a
%                     retained parent grain its own orientation in every column
%  model.pairs      - neighbouring children as indices into model.ori
%  model.len, dir   - length in steps and direction in [0,pi) of their common boundary
%  model.cen        - their centroids in steps, numel(ori) x 2
%  model.vote       - weight of the lamella vote of step 2, 0 for none
%  model.lamellaMove - whether step 2 ends with the lamella moves
%  model.members    - the identity and the twins, members of a host h are h .* model.members
%  model.planes     - the twin planes, the axes of the twins
%  model.dist(i,Q)  - misfit of the nodes i to the parent orientations Q, numel(i) x size(Q,2)
%  model.misfit(i,H) - misfit of the nodes i to the members of the hosts H, numel(i) x numel(members)
%  model.copies(H,cap) - copies of the members of the hosts H that may come within cap of a
%                     candidate in the fundamental region, quaternions 4 x c x members x numel(H)
%  model.fit(i,K)   - misfit of the children i to the members of the hosts of the copies K,
%                     numel(i) x members x numel(H), exact below the cap of K
%  model.fit(i,K,g) - misfit of every child i to the members of its own host g, numel(i) x members
%  model.fit(i,K,g,true) - smallest misfit over the members of each child's host
%  model.f(d,k,i)   - cost of the misfit d of the nodes i at the scale k in E1, uncapped for a
%                     retained parent grain
%  model.f2(d,k,i)  - the same in E2, with the cap twinCap
%  model.refit(i,g,Q,k) - hosts Q of the groups g of the children i refitted, and their fidelity
%  model.voteOnce(i,g,Q,k) - hosts Q of the groups g moved by one vote of their children i, the first
%                     step of refit without its check that the fidelity falls
%  model.join(z,H,pr,k,better) - fidelity of the union of the regions pr(:,1), pr(:,2) under the
%                     better of their hosts or a refit from the better (better true) or the larger
%                     one, and that host
%  model.unary2(z,H,k) - cost of every child on every member in E2, the lamella vote included
%  model.margins(z,H,m,k) - per child the rise of E1 when it alone moves to its best neighbouring
%                     region (move) and the lowest when two regions it borders join, per length
%                     (boundary); the rise of E2 when its domain takes its best other member (domain);
%                     and whether it is a possible twin (possibleTwin)
%  model.E1(z,H,k)  - [E1,fidelity,boundary length] of the regions z with hosts H
%  model.E2(z,H,m,k) - [E2,fidelity,boundary cost] of the members m (1 the host) of the regions z
%  model.scale(z,H) - scale k measured on the children of the regions holding three packets or more
%                     (three variants where the OR has no packets), NaN for fewer than five of them
%  model.onTrace(e,H) - pairs e run along the trace of the twin planes of their host H, numel(e) x twins
%  model.price(e,on,mi,mj) - boundary cost of the pairs e between the members mi and mj
%  model.price(e,on,mi,mj,near) - the same, off the trace half the higher cost where the twin side
%                     lies near a core of its twin, near(:,t,1) of the second child, (:,t,2) of the first
%

isChild = job.isChild; isRet = job.isParent & get_option(varargin,'retained',true);
model.id = [job.grains.id(isChild); job.grains.id(isRet)];
model.nChild = nnz(isChild);
model.ori = job.grains(isChild).meanOrientation;
model.oriParent = orientation.id(job.csParent); model.oriParent = model.oriParent([]);
if any(isRet), model.oriParent = job.grains(isRet).meanOrientation; end
model.a = [job.grains.numPixel(isChild); job.grains.numPixel(isRet)];
model.cand = variants(job.p2c,model.ori,'parent');
model.cand = [model.cand; repmat(model.oriParent(:),1,size(model.cand,2))];
c = project2FundamentalRegion(model.cand);
model.candFR = permute(cat(3,c.a,c.b,c.c,c.d),[3 2 1]);
model.p2c = job.p2c; model.sym = quaternion(model.p2c.CS.properGroup.rot(:));

model.freeZone = get_option(varargin,'freeZone',2*degree);
model.cap = get_option(varargin,'cap',7*degree);
model.twinCap = get_option(varargin,'twinCap',model.cap);
model.lambda = get_option(varargin,'boundaryCost',8);
model.twinCost = get_option(varargin,'twinBoundaryCost',model.lambda*[1/32 1]);
model.traceTol = get_option(varargin,'traceTolerance',20*degree);
% additions to E2, off by default
model.vote = get_option(varargin,'lamellaVote',0);
model.lamellaMove = get_option(varargin,'lamellaMove',false);
model.memberMeans = get_option(varargin,'memberMeans',false);
model.twinRate = get_option(varargin,'twinRate',0);
model.twinCore = get_option(varargin,'twinCore',0);

% common boundary of neighbouring children
gB = job.grains.boundary;
loc = zeros(max(job.grains.id)+1,1); loc(model.id+1) = 1:numel(model.id);
ind = loc(gB.grainId+1);
keep = all(ind,2) & ind(:,1) ~= ind(:,2);
[model.pairs,~,ic] = unique(sort(ind(keep,:),2),'rows');

% length and principal direction of the second moments of the segments, as complex numbers x + iy
V = gB.V; V = complex(V.x,V.y); V = V(keep,:);
c = mean(V,2); d = V(:,1) - V(:,2); w = abs(d);
len = accumarray(ic,w);
S = @(v) accumarray(ic,w.*v) ./ len;
model.len = len ./ job.ebsdPrior.dPos;
model.dir = mod(angle(S(c.^2 + d.^2/12) - S(c).^2)/2,pi);
c = [job.grains(isChild).centroid; job.grains(isRet).centroid]; model.cen = [c.x c.y] ./ job.ebsdPrior.dPos;

% the host and the conjugates s*t*inv(s) of the twin t distinct up to the symmetry of the host
R = quaternion(job.csParent.properGroup.rot);
t = get_option(varargin,'twin',[]); if isempty(t), t = quaternion.id(1,0); end
t = R(:) .* reshape(quaternion(t),1,[]) .* inv(R(:)); t = t(:);
same = reshape(max(abs(dot_outer(reshape(inv(t) .* t.',[],1),R)),[],2),numel(t),[]) > 1 - 1e-9;
[~,first] = max(same,[],1); t = reshape(t(unique(first)),1,[]);
model.members = orientation([quaternion.id, t],job.csParent,job.csParent);
model.planes = normalize(t.axis);

sigma = 2*degree;
% a retained parent grain pays its misfit without free zone and cap
isC = @(i) i(:) <= model.nChild;
f = @(d,k,cap,i) min((max(d - model.freeZone*k*isC(i),0)/(sigma*k)).^2, ((cap - model.freeZone)/sigma)^2 ./ isC(i));
model.f = @(d,k,i) f(d,k,model.cap,i); model.f2 = @(d,k,i) f(d,k,model.twinCap,i);
model.f5 = @(d,k,i) f(d,k,5*degree,i);
model.dist = @(i,Q) dist(model,i,Q);
model.misfit = @(i,H) misfit(model,i,H);
model.copies = @(H,cap) copies(model,H,cap);
model.fit = @(i,K,varargin) fit(model,i,K,varargin{:});
model.onTrace = @(e,H) onTrace(model,e,H);
model.E1 = @(z,H,k) energy1(model,z,H,k);
model.price = @(e,on,mi,mj,varargin) price(model,e,on,mi,mj,varargin{:});
model.E2 = @(z,H,m,k) energy2(model,z,H,m,k);
model.scale = @(z,H) scale(model,z,H);
model.refit = @(i,g,Q,k) refit(model,i,g,Q,k);
model.voteOnce = @(i,g,Q,k) voteOnce(model,i,g,Q,k);
model.join = @(z,H,pr,k,better) join(model,z,H,pr,k,better);
model.unary2 = @(z,H,k) unary2(model,z,H,k);
model.margins = @(z,H,m,k) margins(model,z,H,m,k);

end

function D = misfit(model,i,H)
% misfit of the nodes i to the members of the hosts H

D = dist(model,i,H(:) .* model.members);

end

function D = dist(model,i,Q)
% for a child the angle between its misorientations to Q and the OR, for a retained parent grain
% its angle to Q, in blocks

D = zeros(numel(i),size(Q,2)); i = i(:); c = i <= model.nChild;
for b = 1:2000:numel(i)
  r = b:min(b+1999,numel(i)); rc = r(c(r)); rp = r(~c(r));
  if ~isempty(rc), D(rc,:) = angle(inv(model.ori(i(rc))) .* Q(rc,:),model.p2c); end
  if ~isempty(rp), D(rp,:) = angle(inv(model.oriParent(i(rp) - model.nChild)) .* Q(rp,:)); end
end

end

function K = copies(model,H,cap)
% the symmetric copies of a member m lie in the cells around the symmetries; m*s comes within cap of
% a candidate in the fundamental region, the cell of the identity, only if its angle to the identity is
% at most 2 cap above the smallest; these copies, padded to one number for all members

members = quaternion(H(:)) .* quaternion(model.members); members = members(:).';
% the scalar part of each product ranks the copies by distance to the identity, the nearest first
d = abs(dot(members,inv(model.sym)));
limit = acos(min(max(d,[],1),1)) + cap + 5e-10;
c = max([1, sum(d >= cos(limit) | limit >= pi/2,1)]);
o = zeros(c,numel(members));
for k = 1:c, [~,o(k,:)] = max(d,[],1); d(o(k,:) + size(d,1)*(0:numel(members)-1)) = -inf; end
x = members .* reshape(model.sym(o),c,[]);
K = permute(reshape(cat(3,x.a,x.b,x.c,x.d),c,numel(H),[],4),[4 1 3 2]);

end

function D = fit(model,i,K,g,nearest)
% largest |dot| between the candidates in the fundamental region and the copies K, in blocks of children

c = size(K,2); nm = numel(model.members); nc = size(model.candFR,2);
if nargin > 3
  width = nm;
  if nargin == 5 && nearest, width = 1; end
  F = formulas(nc,nm*c);
  if isempty(F)
    D = zeros(numel(i),width);
    for b = 1:192:numel(i)
      r = b:min(b+191,numel(i));
      X = abs(pagemtimes(model.candFR(:,:,i(r)),'transpose',reshape(K(:,:,:,g(r)),4,nm*c,[]),'none'));
      X = reshape(X,[],width,numel(r));
      D(r,:) = reshape(max(X,[],1),width,[]).';
    end
  else
    D = pageMaxC(model.candFR,double(i),reshape(K,4,nm*c,[]),double(g),F,nm*c/width);
  end
  D = 2*acos(min(D,1));
  return
end

H = size(K,4); K = reshape(K,4,[]).'; X = zeros(nm*H,numel(i));
nb = max(1,floor(1e7 / numel(K) / 6));
for b = 1:nb:numel(i)
  r = b:min(b+nb-1,numel(i));
  Xb = abs(K * reshape(model.candFR(:,:,i(r)),4,[]));
  X(:,r) = reshape(max(max(reshape(Xb,c,nm*H,nc,numel(r)),[],1),[],3),nm*H,[]);
end
D = permute(2*acos(min(reshape(X,nm,H,numel(i)),1)),[3 1 2]);

end

function [E,fid,L] = energy1(model,z,H,k)

fid = sum(model.a .* model.f(min(model.misfit(1:numel(z),H(z)),[],2),k,1:numel(z)));
L = sum(model.len(z(model.pairs(:,1)) ~= z(model.pairs(:,2))));
E = fid + model.lambda * L;

end

function [E,fid,bnd] = energy2(model,z,H,m,k)

U = unary2(model,z,H,k);
fid = sum(U(sub2ind(size(U),(1:numel(z)).',m(:))));

% boundaries between the members of one region
e = find(z(model.pairs(:,1)) == z(model.pairs(:,2)));
i = model.pairs(e,1); j = model.pairs(e,2);
bnd = sum(model.price(e,model.onTrace(e,H(z(i))),m(i),m(j)));
E = fid + bnd;

end

function c = price(model,e,on,mi,mj,near)
% boundary cost of the pairs e on the members mi, mj: host and twin t along the trace of plane t
% at the lower twinBoundaryCost, any other pair of different members at the higher, off the trace
% halved where near says the twin side lies near a core of twin t

t = max(mi,mj) - 1; ht = find(min(mi,mj) == 1 & t > 0); x = sub2ind(size(on),ht,t(ht));
c = repmat(model.twinCost(2),size(e));
c(ht) = model.twinCost(2 - on(x));
if nargin > 5, h = ~on(x) & near(x + numel(on)*(mi(ht) > 1)); c(ht(h)) = c(ht(h)) * (1 - model.twinCore); end
c = model.len(e) .* c .* (mi ~= mj);

end

function on = onTrace(model,e,H)
% within traceTol of the trace of a twin plane inclined by 25 degree or more to the section

n = normalize(H(:) * model.planes);
trace = atan2(n.x,-n.y);
on = abs(mod(trace - model.dir(e) + pi/2,pi) - pi/2) <= model.traceTol & hypot(n.x,n.y) >= sin(25*degree);

end

function k = scale(model,z,H)
% median misfit of the children of the parents holding three packets or more, over 1.6 degree;
% three variants where the OR has no packets, a {111} plane of a cubic parent on a {110} plane of a
% cubic child; retained parent grains do not count; fewer than five such parents measure nothing

z = z(1:model.nChild); a = model.a(1:model.nChild);
[d,m] = min(model.misfit(1:numel(z),H(z)),[],2); Hm = H(z) .* reshape(model.members(m),[],1);
if model.p2c.CS.lattice == 'cubic' && model.p2c.SS.lattice == 'cubic'
  [~,g] = calcVariantId(Hm,model.ori,model.p2c,'packet',...
    Miller({1,1,1},{-1,1,1},{1,-1,1},{1,1,-1},model.p2c.CS),Miller(1,0,1,model.p2c.SS));
else
  g = calcVariantId(Hm,model.ori,model.p2c);
end
[~,~,parent] = unique([z(:) m],'rows');
w = accumarray([parent g(:)],a);
well = sum(w >= 0.1*sum(w,2),2) >= 3;
well = well(parent) & nnz(well) >= 5;

[d,o] = sort(d(well)); a = a(well); a = cumsum(a(o));
k = NaN;
if ~isempty(a), k = d(find(a >= a(end)/2,1)) / (1.6*degree); end
% a median beyond the cap, of children that fit no member, measures nothing
k(k > model.cap / (1.6*degree)) = NaN;

end

function [Q,F] = refit(model,i,g,Q,k)
% hosts Q of the groups g as the area weighted mean of the votes of their children, kept while the
% fidelity falls; a child votes for the host that puts a member onto its nearest candidate

a = model.a; cap = model.cap*k; f = @(d,i) model.f(d,k,i);
K = copies(model,Q,cap);
D = fit(model,i,K,g);
F = accumarray(g,a(i) .* f(min(D,[],2),i),[numel(Q) 1]);
act = find(F > 1e-9); loc = zeros(numel(Q),1);
K = K(:,:,:,act);
for iter = 1:5
  if isempty(act), break; end
  loc(act) = 1:numel(act); r = find(loc(g)); ir = i(r); gr = loc(g(r));
  [S,wv] = votes(model,ir,gr,Q(act),K,D(r,:),cap);
  Q2 = orientation(normalize(S),Q.CS);
  K = copies(model,Q2,cap);
  D2 = fit(model,ir,K,gr); F2 = accumarray(gr,a(ir) .* f(min(D2,[],2),ir),[numel(act) 1]);

  on = accumarray(gr,wv ~= 0,[numel(act) 1]) > 0 & F2 < F(act) - 1e-9;
  Q(act(on)) = Q2(on); F(act(on)) = F2(on); D(r(on(gr)),:) = D2(on(gr),:);
  loc(act) = 0; act = act(on); K = K(:,:,:,on);
end

end

function Q = voteOnce(model,i,g,Q,k)
% hosts Q of the groups g moved by one vote of their children i, the first step of refit without its
% check that the fidelity falls

K = copies(model,Q,model.cap*k);
S = votes(model,i,g,Q,K,fit(model,i,K,g),model.cap*k);
on = norm(S) > 0; Q(on) = orientation(normalize(S(on)),Q.CS);

end


function [S,wv] = votes(model,i,g,Q,K,D,cap)
% sum of the area weighted votes of the children i for the hosts Q of their groups g, from the copies
% K of the hosts and the misfits D, and the weight of every vote: the candidate nearest a copy x of a
% member votes for cand * inv(x) * host, within the cap

nm = numel(model.members); nc = size(model.candFR,2); n = size(model.candFR,3);
[d,m] = min(D,[],2); x = reshape(K,4,[],nm*numel(Q)); c = size(x,2); xm = sub2ind([nm numel(Q)],m,g);
fm = formulas(c,nc);
if isempty(fm), [~,j] = max(reshape(abs(pagemtimes(x(:,:,xm),'transpose',model.candFR(:,:,i),'none')),c*nc,[]),[],1);
else, j = pageMaxC(x,xm,model.candFR,double(i),fm,0); end
[jc,jv] = ind2sub([c nc],j(:));
x = x(:,sub2ind([c nm*numel(Q)],jc,xm)); y = model.candFR(:,sub2ind([nc n],jv,i));
q = @(x) quaternion(x(1,:).',x(2,:).',x(3,:).',x(4,:).');
Qg = quaternion(Q(g)); vote = q(y) .* inv(q(x)) .* Qg;
wv = model.a(i) .* (d < cap) .* sign(vote.a.*Qg.a + vote.b.*Qg.b + vote.c.*Qg.c + vote.d.*Qg.d);
s = @(x) accumarray(g,wv .* x,[numel(Q) 1]);
S = quaternion(s(vote.a),s(vote.b),s(vote.c),s(vote.d));

end


function F = formulas(M,N)
% the formula of pageMaxC that pagemtimes takes at every position of M x N pages of dot products on this
% machine, alone and in a batch; empty where pageMaxC is missing or no formula fits every position

persistent known
key = sprintf('f%d_%d',M,N); if isempty(known), known = struct; end
if ~isfield(known,key)
  known.(key) = [];
  if exist('pageMaxC','file') == 3
    s = RandStream('mt19937ar','Seed',M + 1000*N); A = randn(s,4,M,64); B = randn(s,4,N,64);
    X = pagemtimes(A,'transpose',B,'none'); ok = true(M,N,9); same = true;
    for p = 1:64
      ok = ok & pageMaxC(A(:,:,p),B(:,:,p)) == X(:,:,p);
      same = same && isequal(pagemtimes(A(:,:,p),'transpose',B(:,:,p),'none'),X(:,:,p));
    end
    [has,F] = max(ok,[],3);
    if same && all(has(:)), known.(key) = F; end
  end
end
F = known.(key);

end

function [Fu,Hu] = join(model,z,H,pr,k,better)
% the children of both regions of every pair grouped by the pair, their fidelity under either host
% and under a refit from the better or the larger region's host, and the lowest of the three

nq = size(pr,1); a = model.a; cap = model.cap*k;
[~,zo] = sort(z); rp = [0; cumsum(accumarray(z,1,[numel(H) 1]))]; rl = [pr(:,1); pr(:,2)];
len = rp(rl+1) - rp(rl); i = zo((1:sum(len)).' + repelem(rp(rl) - cumsum([0; len(1:end-1)]),len,1));
g = repelem([1:nq 1:nq].',len,1); qa = H(pr(:,1)); qb = H(pr(:,2));
fid = @(q) accumarray(g,a(i) .* model.f(min(fit(model,i,copies(model,q,cap),g),[],2),k,i),[nq 1]);
F2 = [fid(qa) fid(qb)];
if better, sw = F2(:,2) < F2(:,1); else, ar = accumarray(z,a,[numel(H) 1]); sw = ar(pr(:,2)) > ar(pr(:,1)); end
q0 = qa; q0(sw) = qb(sw); [qr,Fr] = refit(model,i,g,q0,k);
[Fu,b] = min([F2 Fr],[],2); Hu = [qa qb qr]; Hu = Hu(sub2ind([nq 3],(1:nq).',b));

end

function [U,D] = unary2(model,z,H,k)
% the cost a_i f(d) of every child on every member and the lamella vote: a child within the free zone
% of the host and beyond the cap of twin m, or the reverse, votes for its member at the children of
% its region, weighted by a Gaussian of their displacement, 6 s along and 0.8 s across the trace of
% plane m, s the square root of the median child area; where host and twin m both lie within 3
% degree k and the plane is inclined by 25 degree or more to the section, the cost of twin m changes
% by -vote a_i (N_twin - N_host) / (1 + N_twin + N_host)

n = numel(z); D = misfit(model,1:n,H(z)); U = model.a .* model.f2(D,k,1:n);
if model.vote == 0 || size(D,2) == 1, return; end
s = sqrt(median(model.a)); c = model.cen; free = model.freeZone*k; cap = model.twinCap*k;
[i,j] = pointSearch(c,c,15*s,'range');
in = z(i) == z(j) & i ~= j; i = i(in); j = j(in); dv = c(j,:) - c(i,:);
for m = 2:size(D,2)
  v = H(z) * model.planes(m-1); t = atan2(v.x,-v.y); t = t(i);
  G = exp(-(dv(:,1).*cos(t) + dv(:,2).*sin(t)).^2/(2*(6*s)^2) - (dv(:,1).*sin(t) - dv(:,2).*cos(t)).^2/(2*(0.8*s)^2));
  Nt = accumarray(i,G .* (D(j,m) <= free & D(j,1) >= cap),[n 1]);
  Nh = accumarray(i,G .* (D(j,1) <= free & D(j,m) >= cap),[n 1]);
  on = D(:,1) < 3*degree*k & D(:,m) < 3*degree*k & hypot(v.x,v.y) >= sin(25*degree);
  U(:,m) = U(:,m) - model.vote * model.a .* on .* (Nt - Nh) ./ (1 + Nt + Nh);
end

end

function mg = margins(model,z,H,lab,k)
% per child the margins of the two steps and the possible-twin flag

% reliability is calibrated with a cap at 5 degree for both margins of step 1
model.cap = 5*degree;
model.f = model.f5;
n = numel(z); a = model.a; P = model.pairs; w = model.lambda * model.len; f = @(d,i) model.f(d,k,i);
fi = a .* f(min(misfit(model,1:n,H(z)),[],2),1:n); in = z(P(:,1)) == z(P(:,2)); o = find(~in);

% step 1: a child alone into its best neighbouring region, bounded by its boundary inside its region
Ls = accumarray([P(in,1); P(in,2)],[w(in); w(in)],[n 1]);
mg.move = Ls - fi;
mg.boundary = inf(n,1);
if ~isempty(o)
  [cr,~,ic] = unique([P(o,1) z(P(o,2)); P(o,2) z(P(o,1))],'rows'); Lc = accumarray(ic,[w(o); w(o)]);
  dE = a(cr(:,1)) .* f(min(misfit(model,cr(:,1),H(cr(:,2))),[],2),cr(:,1)) - fi(cr(:,1)) + Ls(cr(:,1)) - Lc;
  mg.move = min(mg.move,accumarray(cr(:,1),dE,[n 1],@min,inf));

  % step 1: two neighbouring regions joined, per length of their boundary, the lowest a child borders
  [pr,~,ip] = unique(sort([z(P(o,1)) z(P(o,2))],2),'rows'); Lp = accumarray(ip,model.len(o));
  F0 = accumarray(z,fi,[numel(H) 1]); m = (join(model,z,H,pr,k,true) - F0(pr(:,1)) - F0(pr(:,2)) - model.lambda*Lp) ./ Lp;
  mg.boundary = accumarray([P(o,1); P(o,2)],[m(ip); m(ip)],[n 1],@min,inf);
end

% step 2: domains, connected children of one region on one member, each to its best other member
U = unary2(model,z,H,k); nm = size(U,2); e = find(in); i = P(e,1); j = P(e,2); li = lab(i); lj = lab(j);
on = onTrace(model,e,H(z(i))); V = @(x,y) price(model,e,on,x + 0*i,y + 0*j); V0 = V(li,lj);
d = conncomp(graph(i(li == lj),j(li == lj),[],n)).'; x = d(i) ~= d(j);
T = U - U(sub2ind([n nm],(1:n).',lab(:)));
if any(x)
  for l = 1:nm
    Ai = V(l,lj) - V0; Aj = V(li,l) - V0;
    T(:,l) = T(:,l) + accumarray(i(x),Ai(x),[n 1]) + accumarray(j(x),Aj(x),[n 1]);
  end
end
Dm = zeros(max(d),nm); for l = 1:nm, Dm(:,l) = accumarray(d,T(:,l)); end
Dm(sub2ind(size(Dm),d,lab(:))) = inf; mg.domain = min(Dm(d,:),[],2);

% possible twin: on the host, in a connected set preferring twin m whose gain is 0.4 to 1 of the
% price of turning the set to m
mg.possibleTwin = false(n,1);
for l = 2:nm
  pf = lab(:) == 1 & U(:,l) < U(:,1);
  if ~any(pf), continue; end
  kk = pf(i) & pf(j);
  cc = conncomp(graph(i(kk),j(kk),[],n)).'; cc(~pf) = 0; nc = max([cc; 0]);
  G = accumarray(cc(pf),U(pf,1) - U(pf,l),[nc 1]); out = cc(i) ~= cc(j);
  si = out & cc(i) > 0; sj = out & cc(j) > 0; Vi = V(l,lj) - V(1,lj); Vj = V(li,l) - V(li,1);
  pr2 = accumarray([cc(i(si)); cc(j(sj))],[Vi(si); Vj(sj)],[nc 1]);
  r = inf(nc,1); r(pr2 > 0) = G(pr2 > 0) ./ pr2(pr2 > 0); rc = zeros(n,1); rc(pf) = r(cc(pf));
  mg.possibleTwin = mg.possibleTwin | (pf & rc >= 0.4 & rc < 1);
end

end
