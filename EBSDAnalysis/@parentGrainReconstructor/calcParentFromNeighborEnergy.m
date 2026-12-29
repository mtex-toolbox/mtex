function job = calcParentFromNeighborEnergy(job,varargin)
% parent orientations by the agreement of neighbouring child grains
%
% Every child grain takes one of its variants of the OR as parent orientation P_i, such that the
% neighbour energy
%
%   E = sum_ij l_ij (1 - exp(-w(P_i,P_j)^2 / sigma^2))
%
% is small, the sum over the neighbouring grains i, j, l_ij the length of their common boundary and
% w the misorientation angle of their parent orientations. Below sigma a boundary costs by the
% square of the angle, far above it by its length: the parent orientation may turn slowly within a
% parent grain and jump at a parent grain boundary. No host orientation and no families enter.
%
% A measured parent grain without a neighbouring parent grain that no neighbouring child grain fits
% within 5 degree under the OR, directly or as a twin, is taken as misindexed: it becomes notIndexed
% in job.grains and in the parent map. The other parent grains of the map take part with their own
% orientation as the only candidate.
%
% E is minimised by mean field annealing over the candidates: the weight q_i(u) of candidate u of
% grain i becomes proportional to exp(beta s_i(u)), with beta rising from 1/2 to 64. The support
% s = A (q + c A (q + c A (...))) follows chains of agreeing candidates over depth further grains:
% A q is the share of the boundary of a grain that agrees with a candidate, weighted by
% exp(-w^2 / sigma^2) and by the weights q of the candidates of the neighbours. The chains decide
% where the neighbours alone are tied, as for a packet that fits a parent and its twin alike.
%
% With a twin, a boundary between a parent orientation and its twin agrees by twinWeight where it
% runs along the trace of the twin plane and the plane is inclined by 25 degree or more to the
% section, a coherent twin boundary: the long side of a child grain along that plane then no longer
% speaks for the twin behind it.
%
% Every child grain is transformed to the parent field at its place: the mean of the parent
% orientations around it along the agreeing boundaries, u_i the normalised sum of
% ownWeight L_i P_i and l_ij exp(-w(P_i,P_j)^2 / sigma^2) u_j over its neighbours, L_i its boundary
% length, iterated fieldRounds times. It pools the scatter of single child grains. With the flag
% variant a child grain is transformed to P_i itself, as by calcParentFromVote. A child grain whose
% boundary agrees with no neighbour stays a child grain.
%
% With a twin the grains whose parent orientations agree or are twins of one host form a region:
% from its largest grain outwards every grain takes its member, the host or one of its twins, and its
% own host, its parent orientation turned back from its member.
% <parentGrainReconstructor.calcTwinPixels.html calcTwinPixels> then chooses between host and
% twin pixel by pixel.
%
% Syntax
%   job.calcParentFromNeighborEnergy
%
%   % annealing twins of austenite
%   job.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent))
%
%   % host or twin pixel by pixel
%   job.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent))
%   job.calcTwinPixels
%   parentEBSD = job.calcParentEBSD
%
%   % every child grain to one of its own variants
%   job.calcParentFromNeighborEnergy('variant')
%
% Input
%  job - @parentGrainReconstructor
%
% Output
%  job.grains - the child grains transformed to parent grains
%  job.grains.prop.agreement - share of the boundary of a grain that agrees with its parent
%                 orientation, weighted by exp(-w^2 / sigma^2), NaN for the other grains
%  job.familyTwin  - the twin
%  job.familyHost, job.familyModel - with a twin, the regions and members calcTwinPixels starts from
%
% Options
%  tolerance   - sigma (default 5 degree)
%  chain       - c (default 1)
%  depth       - (default 0, the neighbours alone)
%  twin        - the twin as a mis@orientation of the parent (default none)
%  twinWeight  - (default 1/4)
%  traceTolerance - largest angle between a boundary and the trace of the twin plane (default 20 degree)
%  ownWeight   - weight of the grain's own parent orientation in the field (default 1/10)
%  fieldRounds - (default 10)
%  retained    - whether the parent grains of the map take part (default true)
%
% Flags
%  variant - the child grains take their variant P_i in place of the parent field
%
% References
%
% * R. Hielscher, <https://arxiv.org/abs/2612.43864 Parent grain
% reconstruction by energy minimisation>, arXiv, 2026
%
% See also
% parentGrainReconstructor.calcParentFromRegionEnergy parentGrainReconstructor.calcTwinPixels
% parentGrainReconstructor.calcParentFromVote parentGrainReconstructor.calcParentFromGraph
%

excludeMisindexed(job,get_option(varargin,'twin',[]));

sigma = get_option(varargin,'tolerance',5*degree);
isC = job.isChild; isR = job.isParent & get_option(varargin,'retained',true);
id = [job.grains.id(isC); job.grains.id(isR)]; nC = nnz(isC); n = numel(id);

% candidates as quaternions 4 x nv x n, a retained grain only its own orientation
cand = variants(job.p2c,job.grains(isC).meanOrientation,'parent'); nv = size(cand,2);
Q = nan(4,nv,n); c = quaternion(cand); Q(:,:,1:nC) = permute(cat(3,c.a,c.b,c.c,c.d),[3 2 1]);
if any(isR), c = quaternion(job.grains(isR).meanOrientation); Q(:,1,nC+1:end) = [c.a c.b c.c c.d].'; end

% neighbouring grains and the length of their common boundary
gB = job.grains.boundary; loc = zeros(max(job.grains.id)+1,1); loc(id+1) = 1:n;
ind = loc(gB.grainId+1); keep = all(ind,2) & ind(:,1) ~= ind(:,2);
[pairs,~,ic] = unique(sort(ind(keep,:),2),'rows');
V = gB.V; V = complex(V.x,V.y); V = V(keep,:); mid = mean(V,2); d = V(:,1) - V(:,2);
len = accumarray(ic,abs(d));
% principal direction of every common boundary in [0,pi), from the second moments of its segments
mom = @(v) accumarray(ic,abs(d) .* v) ./ len;
dir = mod(angle(mom(mid.^2 + d.^2/12) - mom(mid).^2)/2,pi);
L = accumarray(pairs(:),[len; len],[n 1]); L(L == 0) = 1;

% the twins s t inv(s) of the parent distinct up to its symmetry, and their axes
R = quaternion(job.csParent.properGroup.rot); T = zeros(4,0); ax = zeros(3,0);
t = get_option(varargin,'twin',[]);
if ~isempty(t)
  t = R(:) .* reshape(quaternion(t),1,[]) .* inv(R(:)); t = t(:);
  same = reshape(max(abs(dot_outer(reshape(inv(t) .* t.',[],1),R)),[],2),numel(t),[]) > 1 - 1e-9;
  [~,first] = max(same,[],1); t = t(unique(first));
  T = [t.a t.b t.c t.d].'; ax = normalize(t.axis); ax = [ax.x ax.y ax.z].';
end
twinWeight = get_option(varargin,'twinWeight',0.25); traceTol = get_option(varargin,'traceTolerance',20*degree);

% agreement exp(-w^2/sigma^2) of every two candidates of neighbouring grains, kept within 3 sigma
S = [R.a(:) R.b(:) R.c(:) R.d(:)].';
if exist('agreementC','file') == 3
  [I,J,K] = agreementC(Q,pairs,len,dir,S,T,ax,sigma,twinWeight,traceTol);
else
  [I,J,K] = agreementOf(Q,pairs,len,dir,S,T,ax,sigma,twinWeight,traceTol);
end
A = sparse([I;J],[J;I],[K;K],n*nv,n*nv);

% mean field annealing from equal weights, the support through chains of agreeing candidates
c = get_option(varargin,'chain',1); depth = get_option(varargin,'depth',0);
q = ones(n,nv)/nv; q(nC+1:end,:) = 0; q(nC+1:end,1) = 1; fixed = [false(nC,1); true(n-nC,1)];
for beta = [2.^(-1:6) 64 64 64]
  h = q;
  for t = 1:depth, h = q + c * reshape(A*h(:),n,nv) ./ L; end
  s = reshape(A*h(:),n,nv) ./ L;
  q(~fixed,:) = exp(beta*(s(~fixed,:) - max(s(~fixed,:),[],2)));
  q(~fixed,:) = q(~fixed,:) ./ sum(q(~fixed,:),2);
end
[~,x] = max(q,[],2);
s = reshape(A*reshape(sparse((1:n).',x,1,n,nv),[],1),n,nv);
agreement = full(s(sub2ind([n nv],(1:n).',x))) ./ L;
p = Q(:,sub2ind([nv n],x.',1:n));

% the parent field, the retained grains keep their orientation
if ~check_option(varargin,'variant')
  i = pairs(:,1).'; j = pairs(:,2).'; self = get_option(varargin,'ownWeight',0.1) * L.';
  [w,sj] = aligned(p(:,i),p(:,j),S); [~,si] = aligned(p(:,j),p(:,i),S);
  k = len.' .* exp(-(2*acos(min(w,1))/sigma).^2);
  u = p;
  for r = 1:get_option(varargin,'fieldRounds',10)
    m = self .* p + rowsum(i,k .* turned(u(:,j),S(:,sj),p(:,i)),n) + rowsum(j,k .* turned(u(:,i),S(:,si),p(:,j)),n);
    u(:,~fixed) = m(:,~fixed) ./ vecnorm(m(:,~fixed));
  end
  p = u;
end

% the regions of one host and the members of their grains, from which calcTwinPixels starts
job.familyTwin = get_option(varargin,'twin',[]); job.familyModel = []; job.familyId = [];
if ~isempty(T)
  model = energyModel(job,varargin{:}); assert(isequal(model.pairs,pairs));
  m = quaternion(model.members);
  [z,member,h,H] = regionMembers(p,pairs,len,model.a,[m.a(:) m.b(:) m.c(:) m.d(:)].',S,sigma);
  ori = @(x) orientation(quaternion(x(1,:).',x(2,:).',x(3,:).',x(4,:).'),job.csParent);
  job.familyHost = ori(H);
  job.familyModel = struct('model',model,'z',z,'member',member,'host',ori(h),'sigma',sigma, ...
    'twinId',repmat(0:numel(m)-1,size(H,2),1));
end

% transform the child grains, a child grain that agrees with no neighbour stays a child grain
ok = agreement(1:nC) > 0; child = find(isC);
job.grains.prop.agreement = nan(length(job.grains),1);
job.grains.prop.agreement(loc(job.grains.id+1) > 0) = agreement(nonzeros(loc(job.grains.id+1)));
job.grains(child(ok)).meanOrientation = orientation(quaternion(p(1,ok).',p(2,ok).',p(3,ok).',p(4,ok).'),job.csParent);
job.grains = job.grains.update;

end

function [z,lab,h,H] = regionMembers(u,pairs,w,a,M,S,tol)
% regions of grains whose parent orientations u are members of one host, the member of every grain
% and its host u inv(M): from the largest grain of the largest set of one orientation outwards, a
% grain takes the member of the host of the neighbour it is reached from that lies within tol of
% its orientation, along the longest boundary first; a grain no member reaches opens a new region
% with its own orientation as host H

n = size(u,2); nm = size(M,2); i = pairs(:,1).'; j = pairs(:,2).';
c = zeros(nm,numel(i));
for m = 1:nm, c(m,:) = aligned(hamilton(u(:,i),M(:,m)),u(:,j),S); end
rel = max(c,[],1) > cos(tol/2); same = c(1,:) > cos(tol/2);
comp = conncomp(graph(i(rel),j(rel),[],n)).'; one = conncomp(graph(i(same),j(same),[],n)).';
A = accumarray(one,a); A = A(one);
src = [i(rel) j(rel)]; dst = [j(rel) i(rel)]; wt = [w(rel); w(rel)]; live = true(size(src));
z = zeros(n,1); lab = zeros(n,1); h = nan(4,n); H = zeros(4,0); nz = 0;
while true
  f = find(live & lab(src).' > 0 & lab(dst).' == 0);
  if isempty(f)
    % the largest grain left of every component opens a region as its host
    un = find(lab == 0);
    if isempty(un), break; end
    [~,o] = sortrows([comp(un) A(un) a(un)],[1 -2 -3]); s = un(o([true; diff(comp(un(o))) ~= 0]));
    z(s) = nz + (1:numel(s)); nz = nz + numel(s); lab(s) = 1; h(:,s) = u(:,s); H = [H u(:,s)]; %#ok<AGROW>
    continue
  end
  es = src(f); ed = dst(f); best = zeros(1,numel(f)); bm = best; bs = best;
  for m = 1:nm
    [c,s] = aligned(hamilton(h(:,es),M(:,m)),u(:,ed),S);
    up = c > best; best(up) = c(up); bm(up) = m; bs(up) = s(up);
  end
  ok = best > cos(tol/2); live(f(~ok)) = false;
  f = f(ok); es = es(ok); ed = ed(ok); bm = bm(ok); bs = bs(ok);
  [~,o] = sort(wt(f),'descend'); [d,first] = unique(ed(o),'stable'); o = o(first);
  lab(d) = bm(o); z(d) = z(es(o));
  h(:,d) = hamilton(hamilton(u(:,d),S(:,bs(o))),[1;-1;-1;-1] .* M(:,bm(o)));
end

end

function [I,J,K] = agreementOf(Q,pairs,len,dir,S,T,ax,sigma,twinWeight,traceTol)
% the agreement K of candidate u of grain i with candidate v of grain j, I = i + n (u-1) and
% J = j + n (v-1), without agreementC

[~,nv,n] = size(Q); I = {}; J = {}; K = {};
for b = 1:500:size(pairs,1)
  r = b:min(b+499,size(pairs,1)); nr = numel(r);
  [k,X,sx] = closeCandidates(Q(:,:,pairs(r,1)),Q(:,:,pairs(r,2)),S,T,cos(1.5*sigma));
  [u,v,e] = ind2sub([nv nv nr],k{1});
  I{end+1} = pairs(r(e),1) + n*(u-1); J{end+1} = pairs(r(e),2) + n*(v-1); %#ok<AGROW>
  K{end+1} = len(r(e)) .* exp(-(2*acos(min(X{1},1))/sigma).^2); %#ok<AGROW>
  % a candidate and the twin of another agree where the boundary runs along the trace of the twin
  % plane and the plane is inclined by 25 degree or more to the section
  for m = 1:size(T,2)
    [u,v,e] = ind2sub([nv nv nr],k{m+1});
    % the normal of the twin plane, the mean of what the two candidates give
    nrm = turnVector(Q(:,sub2ind([nv n],u,pairs(r(e),1))),ax(:,m));
    n2 = turnVector(hamilton(Q(:,sub2ind([nv n],v,pairs(r(e),2))),S(:,sx{m+1})),ax(:,m));
    nrm = (nrm + sign(sum(nrm .* n2,1)) .* n2).' / 2;
    on = abs(mod(atan2(nrm(:,1),-nrm(:,2)) - dir(r(e)) + pi/2,pi) - pi/2) <= traceTol & hypot(nrm(:,1),nrm(:,2)) >= sin(25*degree);
    I{end+1} = pairs(r(e(on)),1) + n*(u(on)-1); J{end+1} = pairs(r(e(on)),2) + n*(v(on)-1); %#ok<AGROW>
    K{end+1} = twinWeight * len(r(e(on))) .* exp(-(2*acos(min(X{m+1}(on),1))/sigma).^2); %#ok<AGROW>
  end
end
I = vertcat(I{:}); J = vertcat(J{:}); K = vertcat(K{:});

end

function [k,X,sx] = closeCandidates(P1,P2,S,T,c)
% the candidates u of the first and v of the second grain of the pairs e, k = sub2ind([nv nv nr],u,v,e),
% where X, the largest |cos| of half the angle between P1(:,u,e) t and P2(:,v,e) s over the symmetries s,
% exceeds c, and the first such s; one cell without twin, then one per twin t

nv = size(P1,2); nr = size(P1,3); ns = size(S,2); k = cell(1,size(T,2)+1); X = k; sx = k;
% the candidates of the second grain times every symmetry, 4 x nv*ns x nr
B = reshape(hamilton(repmat(P2,1,ns),repelem(S,1,nv)),4,nv*ns,nr);
for m = 0:size(T,2)
  P = P1; if m > 0, P = hamilton(P1,T(:,m)); end
  [Y,s] = max(reshape(abs(pagemtimes(P,'transpose',B,'none')),nv,nv,ns,nr),[],3);
  k{m+1} = find(Y > c); X{m+1} = Y(k{m+1}); sx{m+1} = s(k{m+1});
end

end

function [w,b] = aligned(p,q,S)
% per column the largest |cos| of the half angle between p and q s over the symmetries s, and that s

X = abs(pagemtimes(reshape(p,4,1,[]),'transpose',hamilton(reshape(q,4,1,[]),S),'none'));
[w,b] = max(X,[],2); w = reshape(w,1,[]); b = reshape(b,1,[]);

end

function q = turned(q,s,p)
% q s on the side of p

q = hamilton(q,s); q = q .* sign(sum(q .* p,1));

end

function v = turnVector(q,v)
% the vector v turned by the quaternions in the columns of q, 3 x m

w = q(2:4,:); v = repmat(v,1,size(q,2));
v = v + 2 * q(1,:) .* cross(w,v,1) + 2 * cross(w,cross(w,v,1),1);

end

function m = rowsum(g,v,n)
% the columns of v summed by their group g, 4 x n

m = [accumarray(g(:),v(1,:).',[n 1]), accumarray(g(:),v(2,:).',[n 1]), ...
     accumarray(g(:),v(3,:).',[n 1]), accumarray(g(:),v(4,:).',[n 1])].';

end

function r = hamilton(p,q)
% product of the quaternions in the columns of p and q, 4 x m x n

r = [p(1,:,:).*q(1,:) - p(2,:,:).*q(2,:) - p(3,:,:).*q(3,:) - p(4,:,:).*q(4,:); ...
     p(1,:,:).*q(2,:) + p(2,:,:).*q(1,:) + p(3,:,:).*q(4,:) - p(4,:,:).*q(3,:); ...
     p(1,:,:).*q(3,:) - p(2,:,:).*q(4,:) + p(3,:,:).*q(1,:) + p(4,:,:).*q(2,:); ...
     p(1,:,:).*q(4,:) + p(2,:,:).*q(3,:) - p(3,:,:).*q(2,:) + p(4,:,:).*q(1,:)];

end
