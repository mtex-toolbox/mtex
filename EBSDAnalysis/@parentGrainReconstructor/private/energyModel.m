function model = energyModel(job,varargin)
% the child grains, their neighbours and the energies of calcParentFromEnergy and calcTwinsFromEnergy
%
% Syntax
%   model = energyModel(job,'freeZone',2*degree,'cap',5*degree,'boundaryCost',8)
%
% Output
%  model.id         - grain ids of the child grains of job.grains
%  model.ori, a     - their mean orientations and areas in pixels
%  model.cand       - their 24 candidate parent orientations, n x 24
%  model.pairs      - neighbouring children as indices into model.ori
%  model.len, dir   - length in steps and direction in [0,pi) of their common boundary
%  model.n111       - the four {111} planes of the parent, the twin planes
%  model.members    - the identity and the four Sigma3 twins, members of a host h are h .* model.members
%  model.misfit(i,H) - misfit of the children i to the five members of the hosts H, numel(i) x 5
%  model.f(d,k)     - cost of the misfit d at the scale k
%  model.E1(z,H,k)  - [E1,fidelity,boundary length] of the regions z with hosts H
%  model.E2(z,H,m,k) - [E2,fidelity,boundary cost] of the members m (1 the host) of the regions z
%  model.scale(z,H) - scale k measured on the children of the regions holding three packets or more
%  model.onTrace(e,H) - pairs e run along the trace of the four {111} planes of their host H, numel(e) x 4
%  model.price(e,on,mi,mj) - boundary cost of the pairs e between the members mi and mj
%

isChild = job.isChild;
model.id = job.grains.id(isChild);
model.ori = job.grains(isChild).meanOrientation;
model.a = job.grains.numPixel(isChild);
model.cand = variants(job.p2c,model.ori,'parent');
model.p2c = job.p2c;

model.freeZone = get_option(varargin,'freeZone',2*degree);
model.cap = get_option(varargin,'cap',5*degree);
model.lambda = get_option(varargin,'boundaryCost',8);
model.twinCost = get_option(varargin,'twinBoundaryCost',[0.25 8]);
model.traceTol = get_option(varargin,'traceTolerance',20*degree);

% common boundary of neighbouring children
gB = job.grains.boundary;
loc = zeros(max(job.grains.id)+1,1); loc(model.id+1) = 1:numel(model.id);
ind = loc(gB.grainId+1);
keep = all(ind,2) & ind(:,1) ~= ind(:,2);
[model.pairs,~,ic] = unique(sort(ind(keep,:),2),'rows');

% length and principal direction of the second moments of the segments, as complex numbers x + iy
V = gB.V; V = complex(V.x,V.y); V = V(keep,:);
c = mean(V,2); d = V(:,1) - V(:,2); w = abs(d);
S = @(v) accumarray(ic,w.*v) ./ accumarray(ic,w);
model.len = accumarray(ic,w) ./ job.ebsdPrior.dPos;
model.dir = mod(angle(S(c.^2 + d.^2/12) - S(c).^2)/2,pi);

% the host and its four Sigma3 twins
model.n111 = Miller({1,1,1},{-1,1,1},{1,-1,1},{1,1,-1},job.csParent);
model.members = orientation.byAxisAngle(model.n111([1 1:4]),[0 60 60 60 60]*degree);

sigma = 2*degree;
model.f = @(d,k) min((max(d - model.freeZone*k,0)/(sigma*k)).^2, ((model.cap - model.freeZone)/sigma)^2);
model.misfit = @(i,H) misfit(model,i,H);
model.onTrace = @(e,H) onTrace(model,e,H);
model.E1 = @(z,H,k) energy1(model,z,H,k);
model.price = @(e,on,mi,mj) price(model,e,on,mi,mj);
model.E2 = @(z,H,m,k) energy2(model,z,H,m,k);
model.scale = @(z,H) scale(model,z,H);

end

function D = misfit(model,i,H)
% angle between the misorientations from the children i to the members of H and the OR, in blocks

D = zeros(numel(i),5);
for b = 1:2000:numel(i)
  r = b:min(b+1999,numel(i));
  D(r,:) = angle(inv(model.ori(i(r))) .* (H(r) .* model.members),model.p2c);
end

end

function [E,fid,L] = energy1(model,z,H,k)

fid = sum(model.a .* model.f(min(model.misfit(1:numel(z),H(z)),[],2),k));
L = sum(model.len(z(model.pairs(:,1)) ~= z(model.pairs(:,2))));
E = fid + model.lambda * L;

end

function [E,fid,bnd] = energy2(model,z,H,m,k)

D = model.misfit(1:numel(z),H(z));
fid = sum(model.a .* model.f(D(sub2ind(size(D),(1:numel(z)).',m(:))),k));

% boundaries between the members of one region
e = find(z(model.pairs(:,1)) == z(model.pairs(:,2)));
i = model.pairs(e,1); j = model.pairs(e,2);
bnd = sum(model.price(e,model.onTrace(e,H(z(i))),m(i),m(j)));
E = fid + bnd;

end

function c = price(model,e,on,mi,mj)
% boundary cost of the pairs e on the members mi, mj: host and twin t along the trace of plane t
% at the lower twinBoundaryCost, any other pair of different members at the higher

t = max(mi,mj) - 1; ht = min(mi,mj) == 1 & t > 0;
c = repmat(model.twinCost(2),size(e));
c(ht) = model.twinCost(2 - on(sub2ind(size(on),find(ht),t(ht))));
c = model.len(e) .* c .* (mi ~= mj);

end

function on = onTrace(model,e,H)
% within traceTol of the trace of a {111} plane inclined by 30 degree or more to the section

n = normalize(H(:) * model.n111);
trace = atan2(n.x,-n.y);
on = abs(mod(trace - model.dir(e) + pi/2,pi) - pi/2) <= model.traceTol & hypot(n.x,n.y) >= 0.5;

end

function k = scale(model,z,H)
% median misfit of the children of the parents holding three packets or more, over 1.6 degree

[d,m] = min(model.misfit(1:numel(z),H(z)),[],2);
[~,packet] = calcVariantId(H(z) .* model.members(m).',model.ori,model.p2c,...
  'packet',model.n111,Miller(1,0,1,model.p2c.SS));
[~,~,parent] = unique([z(:) m],'rows');
w = accumarray([parent packet],model.a);
well = sum(w >= 0.1*sum(w,2),2) >= 3;
well = well(parent);

[d,o] = sort(d(well)); a = model.a(well); a = cumsum(a(o));
k = d(find(a >= a(end)/2,1)) / (1.6*degree);

end
