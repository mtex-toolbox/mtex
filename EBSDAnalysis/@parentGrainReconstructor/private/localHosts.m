function host = localHosts(model,z,member,ori,k)
% the host of a family as the nodes around a node see it, for every node of calcParentFromRegionEnergy
%
% Of the candidates of a node within 7.5 k degree of its member the one counts at which the candidates of the
% other nodes of its family around it lie densest, all turned back to the host. The local host is the mean
% of these over the nodes of the family within 3 s, s = 4 sqrt(median child area), each weighted by its
% area times exp(-r^2/(2 s^2)), r its distance. In the density a candidate also counts by
% exp(-(w/4 degree)^2), w its angle to the candidate in question.
%
% Input
%  model  - energyModel
%  z      - family of every node
%  member - member of every node, 1 the host
%  ori    - @orientation of the member of every node
%  k      - scale of the misfit
%
% Output
%  host - local host @orientation of every node
%

n = numel(z); C = model.cand; ori = ori(:); M = model.members(:);

% the candidates within the window by their angle to the member, a retained grain its own
[D,o] = sort(angle(C,ori),2); ok = D <= max(7.5*degree*k,D(:,1));
ok(model.nChild+1:end,2:end) = false;
m = max(sum(ok,2)); ok = ok(:,1:m); o = sub2ind(size(C),repmat((1:n).',1,m),o(:,1:m));

% turned back to the host
h = quaternion(ori .* inv(M(member))); Q = zeros(n,4,m);
for a = 1:m
  q = quaternion(project2FundamentalRegion(C(o(:,a)),ori) .* inv(M(member)));
  q = q .* sign(dot(q,h)); Q(:,:,a) = [q.a q.b q.c q.d];
end

% the nodes of the family within 3 s, weighted by area and distance
s = 4*sqrt(median(model.a(1:model.nChild))); [i,j] = pointSearch(model.cen,model.cen,3*s,'range');
f = z(i) == z(j); i = i(f); j = j(f);
w = model.a(j) .* exp(-sum((model.cen(i,:) - model.cen(j,:)).^2,2)/(2*s^2));
W = sparse(i,j,w,n,n);

% density of the candidates of the other nodes at every candidate
dens = zeros(n,m);
for a = 1:m
  for b = 1:m
    e = ok(i,a) & ok(j,b) & i ~= j;
    x = abs(sum(Q(i(e),:,a) .* Q(j(e),:,b),2));
    dens(:,a) = dens(:,a) + accumarray(i(e),w(e) .* exp(-(2*acos(min(x,1))/(4*degree)).^2),[n 1]);
  end
end
dens(~ok) = -1; [~,v] = max(dens,[],2);

% the mean over the family around every node
Q = reshape(permute(Q,[1 3 2]),n*m,4); Q = W * Q(sub2ind([n m],(1:n).',v),:);
host = orientation(normalize(quaternion(Q(:,1),Q(:,2),Q(:,3),Q(:,4))),ori.CS);

end
