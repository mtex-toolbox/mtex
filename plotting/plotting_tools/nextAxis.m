function ax = nextAxis(varargin)

mtexFig = gcm;
if isempty(gcm), mtexFig = newMtexFigure; end
ax = mtexFig.nextAxis(varargin{:});
mtexFig.selectedAxes = ax;

% give the axes its place, as not every plot lays the figure out
mtexFig.drawNow

if nargout == 0, clear ax; end

end