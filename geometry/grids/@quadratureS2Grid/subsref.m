function varargout = subsref(S2G,s)
% overloads subsref

% subindexing S2Grid is vector3d!!
if strcmp(s(1).type,'()')
  [varargout{1:nargout}] = subsref(vector3d(S2G),s);
else
  [varargout{1:nargout}] = builtin('subsref',S2G,s);
end

end
