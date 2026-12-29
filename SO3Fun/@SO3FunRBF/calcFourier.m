function f_hat = calcFourier(SO3F,varargin)
% compute harmonic coefficients of SO3Fun
%
% Syntax
%   f_hat = calcFourier(SO3F)
%   f_hat = calcFourier(SO3F,'bandwidth',L)
%
% Input
%  SO3F - @SO3FunRBF
%  L    - maximum harmonic degree / bandwidth
%
% Output
%  f_hat - harmonic/Fouier/Wigner-D coefficients
%

L = get_option(varargin,'bandwidth',min(SO3F.bandwidth,getMTEXpref('maxSO3Bandwidth')));

% the weights
c = SO3F.weights;

% the center orientations, the adjoint projects onto the symmetric functions
ori = SO3F.center;

varargin = delete_option(varargin,'weights',1);

SO3FH = SO3FunHarmonic.adjoint(ori,c,varargin{:},'bandwidth',L);
SO3FH = reshape(SO3FH,size(SO3F));

SO3FH = conv(SO3FH,SO3F.psi);

% add constant portion
SO3FH = SO3FH + SO3F.c0;

f_hat = SO3FH.fhat;
