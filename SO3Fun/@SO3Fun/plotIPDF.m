function plotIPDF(SO3F,r,varargin)
% plot inverse pole figures
%
% Input
%  odf - @SO3Fun
%  r   - @vector3d specimen directions
%
% Options
%  RESOLUTION - resolution of the plots
%
% Flags
%  antipodal - include <VectorsAxes.html antipodal symmetry>
%  complete  - plot entire (hemi)--sphere
%
% See also
% vector3d.plot saveFigure Plotting Annotations ColorMaps PlotTypes
% SphericalProjections

if ~SO3F.isReal
  if ~getMTEXpref('generatingHelpMode')
    warning(['Imaginary part of complex valued SO3Fun''s is ignored. ' ...
      'In the following only the real part is plotted.'])
  end
  SO3F.isReal = 1;
end


% create a new figure if needed
[mtexFig,isNew] = newMtexFigure('datacursormode',@tooltip,varargin{:});



% maybe we should call this function with add2all
if ~isNew && ~check_option(varargin,'parent') && ...
    ((ishold(mtexFig.gca) && length(r)>1) || check_option(varargin,'add2all'))
  plot(SO3F,varargin{:},'add2all');
  return
end

% every plot command below lays the figure out and the next throws that
% away - hold it until the figure is finished, see layoutHold
if isNew, layoutRelease = layoutHold(mtexFig); end %#ok<NASGU>

for i = 1:length(r)

  if i>1, mtexFig.nextAxis; end

  %  inverse pole density function
  ipdf = radon(SO3F,[],r(i),varargin{:});
  
  % plot it
  [~,cax] = plot(ipdf,'smooth','ensureNonNeg',varargin{:});
  mtexTitle(cax(1),char(r(i),'LaTeX'));

  % store geometry
  [cax.Tag] = deal('ipdf');
  setAllAppdata(cax,'CS',SO3F.CS,'SS',SO3F.SS, ...
    'ipfDirection',r(i));
  
end

if isNew % finalize plot

  % the figure is finished - lay it out, once
  clear layoutRelease

  mtexFig.drawNow('figSize',getMTEXpref('figSize'),varargin{:});
  set(gcf,'Name',['Inverse Pole Figures of ',inputname(1)]);

end

% --------------- tooltip function ------------------------------
function txt = tooltip(~,event)

[h_local,~,value] = getDataCursorPos(mtexFig);

ax = event.Target;
while ~ismember(ax,mtexFig.children), ax = ax.Parent; end


h_local = Miller(h_local,getappdata(ax,'CS'),'uvw');
h_local = round(h_local,'tolerance',3*degree);
txt = [xnum2str(value) ' at ' char(h_local)];

end

end
