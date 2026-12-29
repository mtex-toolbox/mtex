function I = Mv(solver,c,i)
% forward operator
%
% Input
%  solver - Solver
%  c - coefficients
%  i - pole figure index
%

% compute Fourier coefficients
c_ext = c(:) * solver.refl{i};
bw = solver.psi.bandwidth;
fhat = sphericalHarmonicTrafoAdjointmex(bw, double(c_ext(:)), solver.gh{i}{:});

% convolution with kernel function
fhat = 4*pi * fhat .* solver.A;

% evaluate Fourier series at pole figure points r
I = sphericalHarmonicTrafomex(bw, fhat, solver.r{i}{:});

if isfield(solver.pf.prop,'bankId')
  % average values over a bank
  I = accumarray(solver.pf.prop.bankId{i},I,[max(solver.pf.prop.bankId{i}),1],@mean);

  % expand
  I = I(solver.pf.prop.bankId{i});
else

  % sum up specimen symmetry
  I = mean(reshape(I,[],length(solver.pf,i)),1).';
end

end  
