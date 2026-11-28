function [lab,S] = minimizeTwins(model,z,H,k)
% minimiser of E2 by expansion moves, then single child moves, twice
%
% The misfit cost of a child on a member carries the lamella vote of its region. Every expansion
% move is one minimal cut over all children; a move term that is not submodular is truncated. The
% single child moves run by colour classes of the neighbour graph until none lowers E2.
%
% The second pass starts from the members of the first. Off the trace a host-twin boundary costs
% half where the twin side lies in or next to a core, a connected set of three children or more on
% that twin. With p the area share of the children off the member of most area of their region,
% every other member costs a_i max(0, log(0.05 / p)) more. A member holding n >= 3 children of a
% region moves to (1 - rho) h + rho mu, rho = n / (n + 3), mu the area weighted mean of their
% candidates nearest h, and the misfit is measured against it.
%
% Then, with model.lamellaMove, every connected set of two children or more of one region that fit a
% member better than their own moves to it at once where E2 falls, the cores recomputed from the new
% members, until none moves, at most five times.
%
% Input
%  model - energyModel
%  z     - region of every child
%  H     - host @orientation of every region
%  k     - scale of the misfit
%
% Output
%  lab - member of every child, 1 the host
%  S   - the state of the second pass, for minimizePixels: its unary U, the misfits D2 to the
%        members Q (regions x members) moved toward their children, the hosts H, the pairs e of
%        model.pairs inside a region and their trace flags on; taken before the lamella moves, which
%        change none of them, only the members; empty without twins
%
% References
%
% * Y. Boykov, O. Veksler, R. Zabih, Fast approximate energy minimization via graph cuts, IEEE
% Transactions on Pattern Analysis and Machine Intelligence 23 (2001), 1222-1239.
%

n = numel(z); a = model.a; [U,D] = model.unary2(z,H,k); nm = size(U,2); S = [];
e = find(z(model.pairs(:,1)) == z(model.pairs(:,2)));
i = model.pairs(e,1); j = model.pairs(e,2); on = model.onTrace(e,H(z(i)));

% greedy colouring of the neighbour graph
[I,o] = sort([i;j]); nbr = [j;i]; nbr = nbr(o); ptr = [0; cumsum(accumarray(I,1,[n 1]))];
col = zeros(n,1);
for v = 1:n
  used = col(nbr(ptr(v)+1:ptr(v+1))); c = 1;
  while any(used == c), c = c + 1; end
  col(v) = c;
end

lab = solve(U,@(li,lj) model.price(e,on,li + 0*i,lj + 0*j),i,j,col);
if nm == 1, return; end

near = nearOf(lab,i,j,n,nm);

% the members holding three children or more of a region toward the mean of their candidates
Q = H(:) .* reshape(model.members,1,[]); h = Q(sub2ind(size(Q),z,lab));
[~,v] = min(angle(model.cand,h),[],2);
q = project2FundamentalRegion(model.cand(sub2ind(size(model.cand),(1:n).',v)),h);
q = [q.a q.b q.c q.d]; h = [h.a h.b h.c h.d]; q = q .* sign(sum(q .* h,2)) .* a;
[g,~,ig] = unique([z lab],'rows'); m = accumarray(ig,1); mu = zeros(numel(m),4);
for d = 1:4, mu(:,d) = accumarray(ig,q(:,d)); end
[~,first] = unique(ig); rho = m ./ (m + 3); x = (1 - rho) .* h(first,:) + rho .* mu ./ vecnorm(mu,2,2);
x = x(m >= 3,:) ./ vecnorm(x(m >= 3,:),2,2); g = g(m >= 3,:);
Q(sub2ind(size(Q),g(:,1),g(:,2))) = orientation(quaternion(x(:,1),x(:,2),x(:,3),x(:,4)),Q.CS,Q.SS);
D2 = zeros(n,nm); for l = 1:nm, D2(:,l) = angle(inv(model.ori) .* Q(z,l),model.p2c); end

% the twin rate of the map
W = accumarray([z lab],a,[numel(H) nm]); [~,ref] = max(W,[],2); ref = ref(z);
p = sum(a(lab ~= ref)) / sum(a);
U = U + a .* (model.f2(D2,k) - model.f2(D,k) + max(0,log(0.05/max(p,1e-4))) * ((1:nm) ~= ref));
if nargout > 1, S = struct('U',U,'D2',D2,'Q',Q,'H',H,'e',e,'on',on); end

lab = solve(U,@(li,lj) model.price(e,on,li + 0*i,lj + 0*j,near),i,j,col);
if ~model.lamellaMove, return; end

% lamella moves: connected children of one region that fit member l better than their own move to l
% at once where E2 falls, the cores taken from the new members
E2 = @(l) sum(U(sub2ind(size(U),(1:n).',l))) + sum(model.price(e,on,l(i),l(j),nearOf(l,i,j,n,nm)));
E0 = E2(lab);
for pass = 1:5
  moved = false;
  for l = 1:nm
    want = U(:,l) < U(sub2ind(size(U),(1:n).',lab)) & lab ~= l; w = want(i) & want(j) & lab(i) == lab(j);
    cc = conncomp(graph(i(w),j(w),[],n)).'; cc(~want) = 0; sz = accumarray(cc + 1,1);
    for c = find(sz(2:end) >= 2).'
      new = lab; new(cc == c) = l; E1 = E2(new);
      if E1 < E0 - 1e-9, lab = new; E0 = E1; moved = true; end
    end
  end
  if ~moved, break; end
end

end


function near = nearOf(lab,i,j,n,nm)
% the children in or next to a core, three children or more connected on one twin, by twin and side

s = lab(i) == lab(j) & lab(i) > 1; cc = conncomp(graph(i(s),j(s),[],n)).'; cnt = accumarray(cc,1);
core = lab > 1 & cnt(cc) >= 3; ring = false(n,nm-1); r = @(x,t) sub2ind(size(ring),x,lab(t)-1);
ring(r(find(core),core)) = true; ring(r(j(core(i)),i(core(i)))) = true; ring(r(i(core(j)),j(core(j)))) = true;
near = cat(3,ring(j,:),ring(i,:));

end


function lab = solve(U,V,i,j,col)
% expansion moves, then single child moves by colour classes

n = size(U,1); nm = size(U,2);
Ul = @(l) U(sub2ind(size(U),(1:n).',l));
E = @(l) sum(Ul(l)) + sum(V(l(i),l(j)));

[~,lab] = min(U,[],2); best = E(lab);
for sweep = 1:4
  changed = false;
  for al = 1:nm
    A = V(lab(i),lab(j)); B = V(lab(i),al); C = V(al,lab(j));
    q = U(:,al) - Ul(lab) + accumarray(i,C - A,[n 1]) - accumarray(j,C,[n 1]);
    G = digraph([repmat(n+1,n,1); (1:n).'; i],[(1:n).'; repmat(n+2,n,1); j],...
      [max(q,0); max(-q,0); max(B + C - A,0)],n+2);
    [~,~,cs] = maxflow(G,n+1,n+2);
    new = repmat(al,n,1); new(cs(cs <= n)) = lab(cs(cs <= n));
    if E(new) < best - 1e-9, lab = new; best = E(new); changed = true; end
  end
  if ~changed, break; end
end

for sweep = 1:20
  moved = false;
  for c = 1:max(col)
    T = U;
    for l = 1:nm
      T(:,l) = T(:,l) + accumarray(i,V(l,lab(j)),[n 1]) + accumarray(j,V(lab(i),l),[n 1]);
    end
    s = find(col == c); [t,b] = min(T(s,:),[],2);
    ch = t < T(sub2ind(size(T),s,lab(s))) - 1e-9; lab(s(ch)) = b(ch); moved = moved | any(ch);
  end
  if ~moved, break; end
end

end
