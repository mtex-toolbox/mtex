function [z,H] = minimizeFamilies(model,k,z)
% placeholder minimiser of E1, starting from single child grains z
%
% Neighbouring regions merge greedily while E1 falls. A merged region takes the best of the 24
% candidates of the child whose candidate is the host of the larger region.
%

n = numel(model.a);
seed = z; v = ones(n,1); F = zeros(n,1); % host model.cand(seed,v) and fidelity of every region

while true

  % neighbouring regions, their common boundary and the children of both
  e = z(model.pairs); cut = e(:,1) ~= e(:,2);
  [p,~,ic] = unique(sort(e(cut,:),2),'rows'); L = accumarray(ic,model.len(cut));
  R = numel(seed); P = size(p,1);
  if P == 0, break; end
  [pc,c] = find((sparse(1:P,p(:,1),1,P,R) + sparse(1:P,p(:,2),1,P,R)) * sparse(z,1:n,1,R,n));
  pc = pc(:); c = c(:);

  % the best host of every merge and its change of E1
  area = accumarray(z,model.a);
  s = seed(p((1:P).' + P*(area(p(:,2)) > area(p(:,1)))));
  d = min(model.misfit(repelem(c,24),reshape(model.cand(s(pc),:).',[],1)),[],2);
  Fp = accumarray([repelem(pc,24) repmat((1:24).',numel(c),1)],repelem(model.a(c),24) .* model.f(d,k),[P 24]);
  [Fp,o] = min(Fp,[],2);
  dE = Fp - F(p(:,1)) - F(p(:,2)) - model.lambda * L;

  % merge the pairs that lower E1 most for both their regions
  [r,ord] = sortrows([p(:) [dE;dE]]);
  best = zeros(R,1); first = [true; diff(r(:,1)) ~= 0];
  best(r(first,1)) = mod(ord(first)-1,P) + 1;
  m = find(dE < 0 & best(p(:,1)) == (1:P).' & best(p(:,2)) == (1:P).');
  if isempty(m), break; end

  A = p(m,1); B = p(m,2);
  seed(A) = s(m); v(A) = o(m); F(A) = Fp(m);
  keep = true(R,1); keep(B) = false; map = cumsum(keep); map(B) = map(A);
  z = map(z); seed = seed(keep); v = v(keep); F = F(keep);

end

H = model.cand(sub2ind(size(model.cand),seed,v));

end
