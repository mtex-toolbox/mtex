function varargout = subsref(SO3G,s)
% overloads subsref

% subindexing SO3Grid is orientation!!
if strcmp(s(1).type,'()')
  [varargout{1:nargout}] = subsref(orientation(SO3G),s);
else
  [varargout{1:nargout}] = builtin('subsref',SO3G,s);
end

end
