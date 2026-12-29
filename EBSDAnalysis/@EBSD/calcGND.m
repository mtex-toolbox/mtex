function [gnd,rho] = calcGND(ebsd,dS,varargin)
% compute the geometrically necessary dislocation
%
% Formulae are taken from the paper:
%
% Pantleon, Resolving the geometrically necessary dislocation content by
% conventional electron backscattering diffraction, Scripta Materialia,
% 2008
%
% Syntax
%   gnd = calcGND(ebsd,dS)
%
% Input
%  ebsd - @EBSD, gridded or not
%  dS   - @dislocationSystem 
%
% Output
%  gnd  - dislocation energy
%  rho  - dislocation density per dislocation system
%
% See also
% GND

% compute curvature tensors - lattice native, so this works on a plain
% @EBSD as well as on a gridded one, and on hex, which never had a calcGND
kappa = ebsd.curvature(varargin{:});

ori = ebsd.orientations;
gnd = nan(length(ori),1);
if nargout > 1, rho = nan(length(ori),length(dS)); end

% blocks of pixels, to bound the memory
blk = 1e4;
for k = 1:blk:length(ori)

  id = k:min(k+blk-1,length(ori));

  % rotate dislocation systems into specimen coordinates
  dSRot = ori(id) * dS;

  % fit dislocation to curvature tensor
  [rhoBlk,factor] = fitDislocationSystems(kappa(id),dSRot);
  if nargout > 1, rho(id,:) = rhoBlk; end

  % compute dislocation energy
  gnd(id) = factor*sum(abs(rhoBlk .* dSRot.u),2);

end
