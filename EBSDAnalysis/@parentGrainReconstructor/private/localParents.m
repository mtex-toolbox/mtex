function P = localParents(model,z,member,ori,k)
% parent orientation of every node of calcParentFromEnergy: of its candidates within twinCap k of its
% member the one nearest the mean parent orientation of its neighbours on that member, weighted by
% their common boundary, the nearest its member without such a neighbour
%
% One colour class of the neighbour graph at a time takes its candidates, so that sum l_ij |P_i - P_j|^2
% over the neighbours on one member falls, until no node changes, at most 20 rounds.
%
% Input
%  model  - energyModel
%  z      - family of every node
%  member - member of every node, 1 the host
%  ori    - @orientation of the member of every node
%  k      - scale of the misfit
%
% Output
%  P - parent @orientation of every node, a retained parent grain its own
%

n = numel(z); C = model.cand; ori = ori(:);
D = angle(C,ori); allowed = D <= max(model.twinCap*k,min(D,[],2));
[~,v] = min(D,[],2);

% neighbours on one member of one family share its orientation
pr = model.pairs; s = z(pr(:,1)) == z(pr(:,2)) & member(pr(:,1)) == member(pr(:,2));
i = [pr(s,1); pr(s,2)]; j = [pr(s,2); pr(s,1)]; w = [model.len(s); model.len(s)];

% greedy colouring of the neighbour graph
[i,o] = sort(i); j = j(o); w = w(o); ptr = [0; cumsum(accumarray(i,1,[n 1]))];
col = zeros(n,1);
for u = 1:n
  used = col(j(ptr(u)+1:ptr(u+1))); c = 1;
  while any(used == c), c = c + 1; end
  col(u) = c;
end

P = project2FundamentalRegion(C(sub2ind(size(C),(1:n).',v)),ori);
for it = 1:20
  v0 = v;
  for c = 1:max(col)
    e = col(i) == c; ie = i(e); u = unique(ie);
    if isempty(u), continue; end
    q = quaternion(P(j(e))); q = q .* sign(dot(q,quaternion(ori(ie))));
    S = @(x) accumarray(ie,w(e) .* x,[n 1]);
    ref = orientation(normalize(quaternion(S(q.a),S(q.b),S(q.c),S(q.d))),ori.CS);
    Dr = angle(C(u,:),ref(u)); Dr(~allowed(u,:)) = inf; [~,v(u)] = min(Dr,[],2);
    P(u) = project2FundamentalRegion(C(sub2ind(size(C),u,v(u))),ori(u));
  end
  if isequal(v,v0), break; end
end

end
