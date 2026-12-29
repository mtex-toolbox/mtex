function G = localBasis(F,v,centerId,gridId)
% basis values at the neighbors, one row each

[pts,radial] = F.basisPoints(v,centerId,gridId);
G = F.evalBasis(pts);

% an odd basis changes sign between antipodal representatives
if F.antipodal && mod(F.degree,2) == 1
  G(radial < 0,:) = -G(radial < 0,:);
end

end
