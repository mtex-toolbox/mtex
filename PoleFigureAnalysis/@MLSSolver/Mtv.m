function d = Mtv(solver,I,ind)
% adjoined forward operator
%
% Input
%  I - pole figure intensities
%  ind - pole figure index
%
% Output
%  d - coefficients
%

% extension for area detectors
if 0
  I_ext = I(solver.ext);

else % extend specimen symmetry
  lss = numProper(solver.SS);
  I_ext = repmat(I.',lss,1)./lss;
end

% compute Fourier coefficients
bw = solver.psi.bandwidth;
fhat = sphericalHarmonicTrafoAdjointmex(bw, double(I_ext(:)), solver.r{ind}{:});

% convolution with kernel function
fhat = 4*pi*fhat .* solver.A;

% evaluate Fourier series at pole figure points g h_i
d = sphericalHarmonicTrafomex(bw, fhat, solver.gh{ind}{:});
d = reshape(d,length(solver.c),[]) * solver.refl{ind}.';

end
