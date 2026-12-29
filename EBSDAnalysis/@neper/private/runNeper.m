function runNeper(this,args,varargin)
% run Neper in its working folder, since it cuts a path after -o at the first dot

if check_option(varargin,'silent'), args = [args ' >> neper.log']; end

oldDir = cd(this.filePath);
goBack = onCleanup(@() cd(oldDir));

system([this.cmdPrefix 'neper ' args]);

end
