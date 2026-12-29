function check_convolution
% the convolution of two SO3FunRBFs against that of their Fourier coefficients
%
% The two functions share the symmetry between them, which the centers of
% the product have to be averaged over, and keep the outer ones. One weight
% is negative.
%
% See also
% SO3FunRBF/conv SO3FunHarmonic/conv SO3Fun/calcMDF

rng(0)
r = rotation.rand(100);
psi = SO3DeLaValleePoussinKernel('halfwidth',30*degree);
ss = specimenSymmetry('222');

for pg = {'1','mm2','m-3m'}
  cs = crystalSymmetry(pg{1});
  F = SO3FunRBF(orientation.rand(3,cs,ss),psi,[0.5;-0.4;0.9]);
  G = SO3FunRBF(orientation.rand(2,ss,cs),psi,[0.3;0.7],0.2);

  ref = eval(conv(SO3FunHarmonic(F),SO3FunHarmonic(G)),r);
  dev = max(abs(eval(conv(F,G),r) - ref)) / max(abs(ref));
  assert(dev < 1e-5,'check_convolution:RBF', ...
    '%s: the RBF and the harmonic route differ by %.2g',pg{1},dev);
end

% the inverse of a uniform function has its symmetries exchanged too
mdf = calcMDF(uniformODF(cs));
assert(mdf.CS == cs && mdf.SS == cs && norm(eval(mdf,r) - 1) < 1e-12, ...
  'check_convolution:uniform','the MDF of a uniform ODF is not uniform');

disp('check_convolution: passed')

end
