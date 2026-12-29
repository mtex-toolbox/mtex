function init(solver,varargin)

% extract pole figures
pf = solver.pf;

% kernel coefficients
A = solver.psi.A(:);
A = A ./ (2*(0:length(A)-1)+1).';
if pf.antipodal
  A(2:2:end) = 0;
else
  warning('MTEX:missingFlag','Flag antipodal not set in PoleFigure data!');
end
bw = length(A)-1;

% extend coefficients
solver.A = repelem(A,2*(0:bw)+1);

% set constant portion
solver.c0 = 0;

% set up the nodes g h_i
for i = 1:pf.numPF
  
  % TODO: consider the case of no antipodal symmetry
  %
  % rebuild h and l per pole figure, a longer previous superposition would remain
  nh = length(pf.allH{i});
  h = cell(1,nh);
  l = zeros(1,nh);
  for j = 1:nh
    h{j} = unique(symmetrise(pf.allH{i}(j)),'noSymmetry','antipodal');
    l(j) = length(h{j});
  end

  % compute points in the pole figure
  gh = solver.S3G * vertcat(h{:}); % S3G × SS × h
  
  solver.gh{i} = {double(gh.x(:)),double(gh.y(:)),double(gh.z(:))};
  
  % set up superposition coefficients
  solver.refl{i} = repelem(pf.c{i}./l, l);
end

% set up the nodes r
for i = 1:pf.numPF
  r = solver.SS.properGroup * solver.pf.allR{i};
  solver.r{i} = {double(r.x(:)),double(r.y(:)),double(r.z(:))};
end
