function sF = calcDensity(v,varargin)
% calculate a density function out of (weighted) unit vectors
%
% Syntax
%
%   sF = calcDensity(v)
%   sF = calcDensity(v,'weights',w)
%   sF = calcDensity(v,'halfwidth',delta)
%   sF = calcDensity(v,'kernel',psi)
%    f = calcDensity(v,S2G)
%
% Input
%  v   - sampling points for density estimation @vector3d
%  S2G - @vector3d
%  w   - weights, default is all one
%  delta - halfwidth of the kernel, default is 10 degree
%  psi - @S2Kernel function, default is S2 de la Vallee Poussin
%
% Output
%  sF  - @S2Fun
%   f  - function values
%
% Options
%  halfwidth - halfwidth of a kernel
%  kernel    - specify a S2Kernel
%  weights   - vector of weights, with same length as v
%

% determine kernel function
hw = get_option(varargin,'halfwidth',10*degree);
psi = get_option(varargin,'kernel',S2DeLaValleePoussinKernel('halfwidth',hw));

% ignore nans
isBad = isnan(v);
if any(isBad(:))
  w = get_option(varargin,'weights');
  if ~isempty(w), varargin = set_option(varargin,'weights',w(~isBad)); end
  v = subSet(v,~isBad);
end

% the kernel cuts the density to its bandwidth, so the quadrature needs no more
bw = get_option(varargin,'bandwidth',min(psi.bandwidth,getMTEXpref('maxS2Bandwidth')));
sF = 4*pi * S2FunHarmonic.quadrature(v,ones(size(v)),varargin{:},'bandwidth',bw);

% normalize
if ~check_option(varargin,'noNormalization')
  sF = sqrt(4*pi) * sF ./ sF.fhat(1);
end

% convolution with kernel function
sF = conv(sF,psi);

% if required compute function values
if nargin > 1 && isa(varargin{1},'vector3d')
  sF = sF.eval(varargin{1});
end

end