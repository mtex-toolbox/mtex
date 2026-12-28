function [chat, T, Tv, n] = c_hat(varargin)
% return the second moments for bingham test
%
% Input
%  o   -  @EBSD / @orientation / @grain
%
% Output
%  chat  - 4x4 tensor 
%  T     - eigenvalues
%  Tv    - eigenvectors
%  n     - number of points
%
% See also
% bingham_test


if isa(varargin{1},'EBSD')
  varargin{1} = varargin{1}.orientations;
end

[~, q, T, Tv] = mean(varargin{:});
[T, nd] = sort(T,'descend');
Tv = Tv(nd);
n = length(q);

% squared coordinates with respect to the principal axes
x2 = (reshape(double(q),[],4) * reshape(double(Tv),[],4).').^2;
chat = x2.' * x2 ./ n;
