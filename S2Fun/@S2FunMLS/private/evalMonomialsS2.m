function vals = evalMonomialsS2(v,deg,tangent)
% the monomials of degree deg, deg-2, ..., mod(deg,2) on the sphere
%
% x^2+y^2+z^2 = 1 makes every monomial with z^2 redundant, so z appears at
% most linearly. Tangent monomials replace z by its sign: in centered
% coordinates the nodes are close to the north pole, and the sign marks the
% antipodal representatives.

x = v.x(:);
y = v.y(:);
z = v.z(:);
if tangent, z = 1 - 2*(z < 0); end

% the block of x/y degree k is y^k, x*y^(k-1), ..., x^k, i.e. the previous
% block times y, and its last monomial times x
vals = ones(numel(x),(deg + 1) * (deg + 2) / 2);
for k = 1:deg
  prev = k*(k-1)/2 + (1:k);
  vals(:,prev + k) = vals(:,prev) .* y;
  vals(:,prev(k) + k + 1) = vals(:,prev(k)) .* x;
end

% a factor z completes the blocks whose parity differs from the one of deg
isOdd = repelem(mod(deg + (0:deg),2) == 1,1:deg+1);
vals(:,isOdd) = vals(:,isOdd) .* z;

end
