function lab = minimizeTwins(model,z,H,k)
% minimiser of E2 by expansion moves, then single child moves
%
% The misfit cost of a child on a member carries the lamella vote of its region. Every expansion
% move is one minimal cut over all children; a move term that is not submodular is truncated. The single child moves run by colour classes of the neighbour graph until none
% lowers E2.
%
% Input
%  model - energyModel
%  z     - region of every child
%  H     - host @orientation of every region
%  k     - scale of the misfit
%
% Output
%  lab - member of every child, 1 the host
%
% References
%
% * Y. Boykov, O. Veksler, R. Zabih, Fast approximate energy minimization via graph cuts, IEEE
% Transactions on Pattern Analysis and Machine Intelligence 23 (2001), 1222-1239.
%

n = numel(z); D = model.misfit(1:n,H(z)); U = model.a .* model.f(D,k) + lamella(model,z,H,k,D);
e = find(z(model.pairs(:,1)) == z(model.pairs(:,2)));
i = model.pairs(e,1); j = model.pairs(e,2); on = model.onTrace(e,H(z(i)));
V = @(li,lj) model.price(e,on,li + 0*i,lj + 0*j);
Ul = @(l) U(sub2ind(size(U),(1:n).',l));
E = @(l) sum(Ul(l)) + sum(V(l(i),l(j)));

[~,lab] = min(U,[],2); best = E(lab); nm = size(U,2);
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

% greedy colouring of the neighbour graph
[I,o] = sort([i;j]); nbr = [j;i]; nbr = nbr(o); ptr = [0; cumsum(accumarray(I,1,[n 1]))];
col = zeros(n,1);
for v = 1:n
  used = col(nbr(ptr(v)+1:ptr(v+1))); c = 1;
  while any(used == c), c = c + 1; end
  col(v) = c;
end

% single child moves, one colour class at a time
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

function W = lamella(model,z,H,k,D)
% a child within the free zone of the host and beyond the cap of twin m, or the reverse, votes for
% its member at the children of its region, weighted by a Gaussian of their displacement, 6 s along
% and 0.8 s across the trace of plane m, s the square root of the median child area; where host and
% twin m both lie within 3 degree k and the plane is inclined by 30 degree or more to the section,
% W(i,m) = -vote a_i (N_twin - N_host) / (1 + N_twin + N_host)

W = zeros(size(D)); if model.vote == 0, return; end
n = numel(z); s = sqrt(median(model.a)); c = model.cen; free = model.freeZone*k; cap = model.cap*k;
nb = rangesearch(c,c,15*s); i = repelem((1:n).',cellfun(@numel,nb)); j = [nb{:}].';
in = z(i) == z(j) & i ~= j; i = i(in); j = j(in); dv = c(j,:) - c(i,:);
for m = 2:size(D,2)
  v = H(z) * model.planes(m-1); t = atan2(v.x,-v.y); t = t(i);
  G = exp(-(dv(:,1).*cos(t) + dv(:,2).*sin(t)).^2/(2*(6*s)^2) - (dv(:,1).*sin(t) - dv(:,2).*cos(t)).^2/(2*(0.8*s)^2));
  Nt = accumarray(i,G .* (D(j,m) <= free & D(j,1) >= cap),[n 1]);
  Nh = accumarray(i,G .* (D(j,1) <= free & D(j,m) >= cap),[n 1]);
  on = D(:,1) < 3*degree*k & D(:,m) < 3*degree*k & hypot(v.x,v.y) >= 0.5;
  W(:,m) = -model.vote * model.a .* on .* (Nt - Nh) ./ (1 + Nt + Nh);
end

end
