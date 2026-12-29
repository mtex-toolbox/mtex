function [M,byId] = twinMembers(twin,cs)
% the misorientations M of a host to itself and its twins, byId with the twins of these twins as well,
% so that the member with twinId t of a host h is h .* byId(t+1)

% the conjugates s*t*inv(s) of the twin t distinct up to the symmetry of the host
R = quaternion(cs.properGroup.rot);
if isempty(twin), t = quaternion.id(1,0); else, t = quaternion(twin); end
t = R(:) .* reshape(t,1,[]) .* inv(R(:)); t = t(:);
same = reshape(max(abs(dot_outer(reshape(inv(t) .* t.',[],1),R)),[],2),numel(t),[]) > 1 - 1e-9;
[~,first] = max(same,[],1); t = reshape(t(unique(first)),1,[]);

M = orientation([quaternion.id, t],cs,cs);
pairs = t(:) .* t(:).';
byId = orientation([quaternion.id, t, pairs(~eye(numel(t))).'],cs,cs);

end
