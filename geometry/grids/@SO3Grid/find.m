function [ind,d] = find(SO3G,o,epsilon,varargin)
% return indece and distance of all nodes within a eps neighborhood
%
% Syntax  
%   [ind,dist] = find(SO3G,nodes,radius)
%
% Input
%  SO3G   - @SO3Grid
%  nodes  - @quaternion
%  radius - double
%
% Output
%  ind  - index of the closes grid point
%  dist - misorientation angle
%

if check_option(varargin,'exact')

  d = dot_outer(SO3G,o);
  
  if isempty(epsilon)
    [d,ind] = max(d,[],1);
  else
    ind = d>cos(epsilon/2);
  end

elseif isempty(SO3G)
  
  ind = [];
  d = [];
  
else
  
  q = quaternion(o);
  
  % all rotations of SS, as alpha covers only a part of the full circle
  qcs = quaternion(rotation_special(SO3G.CS));
  qss = quaternion(SO3G.SS);
  palpha = 2*pi;

  if nargin == 2 && (isempty(SO3G.center) || angle(SO3G.center) < 1e-6)
    % the rotations about Z only shift alpha, the nearest node has the nearest alpha
    qss = inv(quaternion(rotation_special(SO3G.SS)));
    palpha = 2*pi / SO3G.SS.multiplicityZ;
  elseif ~isempty(SO3G.center)
    qss = inv(SO3G.center) * qss; %#ok<MINV>
  end
  
  % extract SO3Grid
  [ybeta,yalpha,ialphabeta] = getdata(SO3G.alphabeta);
  ygamma = double(SO3G.gamma);
  igamma = cumsum([0,GridLength(SO3G.gamma)]);
  sgamma = [SO3G.gamma.min];
  pgamma = SO3G.gamma(1).period;

  % search for nearest neighbour
  if nargin == 2 

    d = zeros(length(q),1);
    ind = zeros(length(q),1);
    
    for is = 1:length(qss)
      for ic = 1:length(qcs)

        % double as the mex functions below read their input with mxGetPr
        [xalpha,xbeta,xgamma] = Euler(qss(is) * transpose(q(:)*qcs(ic)),'ZYZ');
        xalpha = double(xalpha); xbeta = double(xbeta); xgamma = double(xgamma);

        [hind,hd] = SO3Grid_find(yalpha,ybeta,ygamma,sgamma,int32(igamma), ...
          int32(ialphabeta),palpha,pgamma, xalpha,xbeta,xgamma);

        ind_better = hd > d;
        ind(ind_better) = hind(ind_better);
        d  = max(hd,d);
            
      end
    end    

    % the nearest column of gamma may have a hole at the point, search the other columns as well
    far = find(d < cos(0.4*SO3G.resolution));
    if ~isempty(far)
      [dFar,indFar] = max(dot_outer(SO3G,q(far),'epsilon',1.5*SO3G.resolution),[],1);
      isBetter = full(dFar(:)) > d(far);
      ind(far(isBetter)) = indFar(isBetter);
      d(far(isBetter)) = dFar(isBetter);
    end

  else % search for environment    
    
    ind = logical(sparse(length(SO3G),length(q)));
    
    % for all symmetries
    for is = 1:length(qss)
      for ic = 1:length(qcs)

        % double as the mex functions below read their input with mxGetPr
        [xalpha,xbeta,xgamma] = Euler(qss(is) * transpose(q(:)*qcs(ic)),'ZYZ');
        xalpha = double(xalpha); xbeta = double(xbeta); xgamma = double(xgamma);

        ind = ind | SO3Grid_find_region(yalpha,ybeta,ygamma,sgamma,int32(igamma), ...
          int32(ialphabeta),palpha,pgamma, xalpha,xbeta,xgamma,double(epsilon));
            
      end
    end
  end  
end
