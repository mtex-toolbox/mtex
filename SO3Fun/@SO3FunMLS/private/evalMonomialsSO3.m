function vals = evalMonomialsSO3(ori,deg,tangent)
% the monomials of degree deg, deg-2, ..., mod(deg,2) on the unit quaternions
%
% a^2+b^2+c^2+d^2 = 1 makes every monomial with a^2 redundant, so a appears
% at most linearly. Tangent monomials replace a by its sign: in centered
% coordinates the nodes are close to the identity.

a = ori.a(:);
b = ori.b(:);
c = ori.c(:);
d = ori.d(:);
if tangent, a = 1 - 2*(a < 0); end

% the block of b/c/d degree k is d^k, c*d^(k-1), ..., c^k, b*d^(k-1), ..., b^k,
% i.e. the b-free part of the previous block times d, its last monomial times
% c, and the whole previous block times b
blockSize = (1:deg+1) .* (2:deg+2) / 2;
last = cumsum(blockSize);
vals = ones(numel(a),last(end));
for k = 1:deg
  prev = last(k) - blockSize(k) + (1:blockSize(k));
  vals(:,last(k) + (1:k)) = vals(:,prev(1:k)) .* d;
  vals(:,last(k) + k + 1) = vals(:,prev(k)) .* c;
  vals(:,last(k) + k + 1 + (1:blockSize(k))) = vals(:,prev) .* b;
end

% a factor a completes the blocks whose parity differs from the one of deg
isOdd = repelem(mod(deg + (0:deg),2) == 1,blockSize);
vals(:,isOdd) = vals(:,isOdd) .* a;

end
