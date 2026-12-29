function fhat = WignerD(cs,varargin)
% Wigner-D functions w.r.t. symmetry
%
% Syntax
%   D = WignerD(cs,'bandwidth',L)
%   Dl = WignerD(cs,'degree',l)
%
% Input
%  cs - @symmetry
%
% Options
%  bandwidth - harmonic degree of series expansion
%  degree    - number or array, single degree reshapes result
%  rotations - average these rotations instead of the proper group
%
% Flags
%  quadrature - use quadrature (nfsoft) based method
%  atLeast    - the stored coefficients, which may go beyond the bandwidth
%
% See also
% sphericalY WignerD

assert(nargin>2,'Not enough input arguments.')
persistent store
% if nargin<2
%   varargin={2};
% end
% if isa(varargin{1},'double')
%   varargin = ['degree',varargin];
% end

L = get_option(varargin,'bandwidth',getMTEXpref('maxSO3Bandwidth'));
l = get_option(varargin,{'order','degree'},0:L);
L = max(l);

% the rotations whose Wigner-D matrices are averaged, by default those of
% the proper group
rot = get_option(varargin,'rotations',[]);
own = isempty(rot);
if own, rot = cs.properGroup.rot; end

% check storage
if own && isfield(cs.opt,'fhat') && length(cs.opt.fhat)>=deg2dim(L+1)
  fhat = cs.opt.fhat;
  if ~check_option(varargin,'atLeast'), fhat = degrees(fhat,l); end
  return

end

% symmetry
CS = cs.properGroup;

if check_option(varargin,'quadrature') % use quadrature

  fhat = wignerDquadrature(CS,L);
  
  fhat(abs(fhat)<1e-5) = 0;
  fhat = sparse(fhat);

  % write to storage
  cs.opt.fhat = fhat;
  
  fhat = degrees(fhat,l);

else % direct computation

  % symmetry objects are created anew all the time, so the sums are also
  % stored by the rotations of the group
  if isempty(store), store = containers.Map; end
  key = groupKey(rot);
  if isKey(store,key) && length(store(key)) >= deg2dim(L+1)
    fhat = store(key);
  else
    fhat = wignerTrafoAdjointmex(L,ones(length(rot),1),[1 1],rot.a(:),rot.b(:),rot.c(:),rot.d(:))./length(rot);
    fhat(abs(fhat)<1e-12) = 0;
    fhat = sparse(fhat);
    if store.Count >= 32, remove(store,keys(store)); end
    store(key) = fhat;
  end

  % write to storage
  if own, cs.opt.fhat = fhat; end
  fhat = degrees(fhat,l);

end

end


function fhat = wignerDquadrature(CS,L)

c = ones(1,numSym(CS))/numSym(CS);
if L<200
  SO3F = SO3FunHarmonic.quadrature(CS.rot,c,'bandwidth',L,'nfsoft');
else
  ori = orientation(CS.rot,CS);
  SO3F = SO3FunHarmonic.quadrature(ori,c,'bandwidth',L,'directComputation','skipSymmetrise');
end
fhat = SO3F.fhat;

end



function key = groupKey(rot)
% the rotations as a string, independent of their order and of the sign of
% the quaternions

Q = [rot.a(:) rot.b(:) rot.c(:) rot.d(:)];
[~,j] = max(abs(Q) > 1e-9,[],2);
Q = Q .* sign(Q(sub2ind(size(Q),(1:size(Q,1))',j)));
key = sprintf('%d,',sortrows(round(Q*1e9)));

end


function fhat = degrees(fhat,l)
% the coefficients of the degrees l, a leading block 0:L without indexing

if isequal(l(:)',0:max(l))
  n = deg2dim(max(l)+1);
  if length(fhat) == n, return; end
  [i,~,v] = find(fhat);
  fhat = sparse(i(i<=n),1,v(i<=n),n,1);
else
  fhat = fhat(cell2mat(arrayfun(@(i) deg2dim(i)+1:deg2dim(i+1),l(:)','UniformOutput',false)));
end

end
