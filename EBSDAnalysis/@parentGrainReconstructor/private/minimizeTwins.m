function [lab,S] = minimizeTwins(model,z,H,k)
% minimiser of E2 by expansion moves, then single child moves
%
% Every expansion move is one minimal cut over all children; a move term that is not submodular is
% truncated. The single child moves run by colour classes of the neighbour graph until none lowers E2.
%
% Input
%  model - energyModel
%  z     - region of every child
%  H     - host @orientation of every region
%  k     - scale of the misfit
%
% Output
%  lab - member of every child, 1 the host
%  S   - the state calcTwinPixels starts from: the unary U, the misfits D2 to the members Q
%        (regions x members), the hosts H and the pairs e of model.pairs inside a region; empty
%        without twins
%
% References
%
% * Y. Boykov, O. Veksler, R. Zabih, Fast approximate energy minimization via graph cuts, IEEE
% Transactions on Pattern Analysis and Machine Intelligence 23 (2001), 1222-1239.
%

n = numel(z); nm = numel(model.members); S = [];
if nm == 1
  lab = ones(n,1);
  return
end
[U,D] = model.unary2(z,H,k);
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
S = struct('U',U,'D2',D,'Q',H(:) .* model.members,'H',H,'e',e);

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
    move = expansionCut(q,i,j,max(B + C - A,0));
    new = lab; new(move) = al;
    value = E(new);
    if value < best - 1e-9, lab = new; best = value; changed = true; end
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
