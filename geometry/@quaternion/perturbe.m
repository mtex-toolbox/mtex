function q = perturbe(q,eps)
% pertube data randomly by epsilon

odf_pertube = unimodalODF(quaternion.id,'halfwidth',eps);
q = reshape(quaternion(discreteSample(odf_pertube,length(q))),size(q)) .* q;
