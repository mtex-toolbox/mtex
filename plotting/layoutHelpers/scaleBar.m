classdef scaleBar < handle
% Inserts a scale bar on the current ebsd or grain map.
%
% Above the bar and its label the same box also indicates how the specimen
% reference frame is aligned on screen: an arrow for every axis that has a
% component within the screen plane, and a circled dot / circled cross for
% the axis pointing out of / into the screen. This can be switched off by
% the option |'refFrame','off'| or globally by
% |setMTEXpref('showRefFrame','off')|.
%
% The scale bar reads the plotting convention back from the axes camera
% via <plottingConvention.html plottingConvention.getView> and
% realigns itself whenever the map is reoriented, e.g. via
% <plottingConvention.html plottingConvention.setView> or one of
% <plotx2north.html plotx2north>, <plotzOutOfPlane.html plotzOutOfPlane>,
% etc. - this works no matter which @plottingConvention object was used to
% apply the view, since it never relies on a cached reference to it. The
% reference frame indicator is derived from that same convention, so it
% always shows the alignment actually in effect.
%
% Syntax
%   sB = scaleBar(mP, scanUnit)
%   sB = scaleBar(mP, scanUnit, 'SBBackgroundColor', 'k', 'SBLineColor', 'w', ...
%     'SBBackgroundAlpha', 0.6, 'Location', 'nw')
%
% Input
%  mP        - the @mapPlot the scale bar is attached to
%  scanUnit  - units of the xy coordinates of the ebsd scan (e.g., 'um')
%
% Options
%  SBBackgroundColor - background color (ColorSpec)
%  SBBackgroundAlpha - background transparency (scalar 0<=a<=1)
%  SBLineColor       - border and text color (ColorSpec)
%  Length            - fixed scale bar length (in scanUnit units); if not
%                       given (default) a nice round length close to 10% of
%                       the map width is chosen automatically and kept up to
%                       date as the map is zoomed or resized
%  Location          - corner of the map the bar is drawn in:
%                       'sw' (default), 'se', 'nw', 'ne'
%  refFrame          - 'on' / 'off' - show the reference frame, defaults to
%                       the |showRefFrame| preference
%  refFrameDirs      - @vector3d, the directions to indicate
%                       (default xvector, yvector, zvector)
%  refFrameLabels    - cell of char, their labels; default are the axes
%                       names of the frame the data lives in, e.g.
%                       X1, Y1, Z1 or RD, TD, ND
%
% Example
%
%   % use a scale bar on the aachen mtexdata
%   mtexdata aachen
%   plot(ebsd,'SBBackgroundColor','k','SBLineColor','w', ...
%     'SBBackgroundAlpha',0.6,'Location','nw')
%


properties (Hidden = true)
  hgt      % handle of the hgtransform grouping the scale bar graphics
  lastLayout = {}          % memo of the inputs of the last layout (see update)
  lastZ = NaN              % the plane the bar was last laid out in (see update)
  lastExtent = []          % label footprint the last layout was measured against
  updating logical = false % re-entrance guard for update
  normal = vector3d.Z      % the map's normal - the bar shows only when the map is seen along it
end

properties
  txt                      % handle of the text
  shadow                   % handle of the shadow
  ruler                    % handle of the ruler
  rfArrows                 % handle of the reference frame arrows (patch)
  rfSymbol                 % handle of the out of screen symbol (line)
  rfLabels                 % handles of the reference frame labels (text)
end

properties (SetObservable)
  backgroundColor = 'k'    % background color (ColorSpec)
  backgroundAlpha = 0.6    % background transparency (scalar 0<=a<=1)
  scanUnit        = 'um'   % units of the xy coordinates of the ebsd scan (e.g., 'um')
  lineColor       = 'w'    % border color and text color (ColorSpec)
  length          = NaN    % desired scale bar length
  refFrameDirs   = vector3d.byXYZ(eye(3)) % directions of the reference frame
  refFrameLabels = {'x','y','z'}          % their labels
end

properties (SetObservable)
  location = 'sw'          % corner of the map: 'sw', 'se', 'nw', 'ne'
  refFrame = 'on'          % show the reference frame indicator: 'on', 'off'
  visible  = 'on'          % show the scale bar: 'on', 'off'
end


methods

  function sB = scaleBar(mP,scanUnit,varargin)

    sB.scanUnit = scanUnit;
    sB.normal = mP.how2plot.outOfScreen;
    sB.hgt = hgtransform('parent',mP.ax);
    sB.shadow = patch('parent',sB.hgt,'Faces',1,'Vertices',[NaN NaN NaN],'EdgeColor','none');
    sB.txt = text('parent',sB.hgt,'string','1mm','position',[NaN,NaN],...
      'Interpreter',getMTEXpref('textInterpreter'),'FontSize',getMTEXpref('FontSize'));
    sB.ruler = patch('parent',sB.hgt,'Faces',1,'Vertices',[NaN NaN NaN]);

    % the reference frame indicator - all filled parts share one patch
    sB.rfArrows = patch('parent',sB.hgt,'Faces',1,'Vertices',[NaN NaN],...
      'EdgeColor','none');
    sB.rfSymbol = line('parent',sB.hgt,'XData',NaN,'YData',NaN,'LineWidth',1);
    sB.rfLabels = gobjects(1,3);
    for k = 1:3
      sB.rfLabels(k) = text('parent',sB.hgt,'string','','position',[NaN,NaN],...
        'Interpreter',getMTEXpref('textInterpreter'),'FontSize',getMTEXpref('FontSize'));
    end

    % the bar is positioned from the axes limits, must not contribute to
    % them and, as an overlay, is not clipped by them
    set([sB.shadow, sB.txt, sB.ruler, sB.rfArrows, sB.rfSymbol, sB.rfLabels],...
      'XLimInclude','off','YLimInclude','off','ZLimInclude','off','Clipping','off');

    % label the indicator with the axes names of the frame the data lives in
    fr = getClass(varargin,'referenceFrame',specimenFrame.default);
    sB.refFrameLabels = fr.axesNames;

    % apply user options
    sB.backgroundColor = get_option(varargin,'SBBackgroundColor',sB.backgroundColor);
    sB.backgroundAlpha = get_option(varargin,'SBBackgroundAlpha',sB.backgroundAlpha);
    sB.lineColor       = get_option(varargin,'SBLineColor',sB.lineColor);
    sB.length          = get_option(varargin,'Length',sB.length);
    sB.location        = get_option(varargin,'Location',sB.location);
    sB.refFrameDirs    = get_option(varargin,'refFrameDirs',sB.refFrameDirs);
    sB.refFrameLabels  = get_option(varargin,'refFrameLabels',sB.refFrameLabels);
    sB.refFrame        = get_option(varargin,'refFrame',...
      getMTEXpref('showRefFrame','on'));

    % redraw whenever the axes is resized, zoomed, panned or reoriented
    hax = mP.ax;
    hListener(1) = addlistener(hax,'Position',      'PostSet', @(~,~) sB.update(true));
    hListener(2) = addlistener(hax,'CameraPosition','PostSet', @(~,~) sB.update);
    hListener(3) = addlistener(hax,'CameraUpVector','PostSet', @(~,~) sB.update);
    hListener(4) = addlistener(hax,'XLim',          'PostSet', @(~,~) sB.update);
    hListener(5) = addlistener(hax,'YLim',          'PostSet', @(~,~) sB.update);
    hListener(6) = addlistener(hax,'ZLim',          'PostSet', @(~,~) sB.update);

    % a uiaxes in a uigridlayout is sized without writing Position, so watch MarkedClean
    hListener(7) = addlistener(hax,'MarkedClean',    @(~,~) sB.checkGeometry);

    % tie the listeners to the graphics, appdata is cleared before the next scale bar
    addlistener(sB.hgt, 'ObjectBeingDestroyed', @(~,~) delete(hListener(isvalid(hListener))));

    addlistener(sB,'length',          'PostSet', @(~,~) sB.update);
    addlistener(sB,'scanUnit',        'PostSet', @(~,~) sB.update);
    addlistener(sB,'lineColor',       'PostSet', @(~,~) sB.update);
    addlistener(sB,'backgroundColor', 'PostSet', @(~,~) sB.update);
    addlistener(sB,'backgroundAlpha', 'PostSet', @(~,~) sB.update);
    addlistener(sB,'location',        'PostSet', @(~,~) sB.update);
    addlistener(sB,'refFrame',        'PostSet', @(~,~) sB.update);
    addlistener(sB,'refFrameDirs',    'PostSet', @(~,~) sB.update);
    addlistener(sB,'refFrameLabels',  'PostSet', @(~,~) sB.update);
    addlistener(sB,'visible',         'PostSet', @(~,~) sB.update);

  end

  function setOnTop(sB)
    % Bring the bar in front of everything else in the axes. The child
    % order settles ties between coplanar objects, the plane the bar is
    % drawn in settles the rest (see update) - both have to be redone
    % whenever something was plotted on top of the map.
    %
    % Call this after adding content to a map that is already there, MTEX
    % does so in EBSD/plot and grain2d/plot. It is not automatic: MATLAB
    % recomputing the z limits because new content appeared fires no
    % listener the bar could hook into (ZLim/PostSet only reacts to limits
    % that are set explicitly), so the only alternative would be to
    % recheck on every single redraw.

    try
      c = sB.hgt.Parent.Children;
      if ~isempty(c) && c(1) ~= sB.hgt
        uistack(sB.hgt,'top')
      end
    end

    % during update the bar has just been laid out for the current plane,
    % and calling back into it would recurse
    if sB.updating || isempty(sB.hgt) || ~isvalid(sB.hgt), return; end
    [z, zBack] = barPlanes(get(sB.hgt,'Parent'));
    if ~isequal([z, zBack], sB.lastZ), sB.update; end

  end

  function unlock(sB)
    sB.updating = false;
  end


  function set.visible(sB,value)
    onOff = {'off','on'};
    if islogical(value), value = onOff{1+value}; end
    sB.visible = lower(char(value));
  end

  function set.location(sB,loc)
    aliases = struct('sw','sw','se','se','nw','nw','ne','ne',...
      'southwest','sw','southeast','se','northwest','nw','northeast','ne');
    loc = lower(loc);
    if ~isfield(aliases,loc)
      error('mtex:scaleBar:location',...
        'Unknown scale bar location "%s". Use one of sw, se, nw, ne.',loc);
    end
    sB.location = aliases.(loc);
  end

  function set.refFrame(sB,value)
    % accept the same spellings as the 'micronbar' option does
    onOff = {'off','on'};
    if islogical(value), value = onOff{1+value}; end
    value = lower(char(value));
    if ~any(strcmp(value,onOff))
      error('mtex:scaleBar:refFrame',...
        'Unknown reference frame visibility "%s". Use ''on'' or ''off''.',value);
    end
    sB.refFrame = value;
  end

  function checkGeometry(sB)
    % Called after every render of the axes (MarkedClean). The whole
    % layout is derived from how much of the map one line of the label
    % covers, so that footprint is at the same time the probe for "did the
    % axes' pixel geometry change": a resized window, an axes that just
    % got its size from a layout manager, a colorbar taking a slice off
    % it. Only its width and height are compared - the position within it
    % is what the layout moves around, and comparing that would make every
    % layout trigger the next one.
    if sB.updating || isempty(sB.hgt) || ~isvalid(sB.hgt) || ...
        isempty(sB.txt) || ~isvalid(sB.txt), return, end

    e = get(sB.txt,'Extent');
    if ~isequaln(e(3:4), sB.lastExtent), sB.update(true); end
  end

  function update(sB, forceLayout)

    % forceLayout skips the memo below, a changed pixel geometry is not part of its key
    if nargin < 2, forceLayout = false; end

    % a listener attached to the axes can outlive the scale bar it belonged to
    if isempty(sB.hgt) || ~isvalid(sB.hgt)
      return
    end

    % re-entrance guard: the drawnow further down flushes pending layout,
    % which can fire the very listeners that call this method again
    if sB.updating
      return
    end
    sB.updating = true;
    restoreGuard = onCleanup(@() sB.unlock); %#ok<NASGU>

    ax = get(sB.hgt,'Parent');

    % skip while the camera is only half updated, a notification follows
    if isappdata(ax,'MTEXcameraUpdate'), return; end

    % read the plotting convention back from the axes camera, not from a cache
    pC = plottingConvention.getView(ax);

    % a map seen from anywhere but along its normal is a 3d view - there
    % the axes labels give the scale and the bar stays out of the picture
    faceOn = abs(dot(pC.outOfScreen,sB.normal)) > cos(degree);
    onOff = {'off','on'};
    sB.hgt.Visible = onOff{1 + (faceOn && strcmp(sB.visible,'on'))};
    if ~faceOn, return; end

    % the bar is laid out on screen - east, north and towards the viewer -
    % and a point [u v w] there sits at [u v w] * R in data coordinates
    R = [pC.east.xyz; pC.north.xyz; pC.outOfScreen.xyz];

    % the screen projection of the reference frame directions
    showRF = strcmp(sB.refFrame,'on') && ~isempty(sB.refFrameDirs);
    if showRF
      rfScreen = normalize(sB.refFrameDirs(:)).xyz * R.';
    else
      rfScreen = [];
    end

    % the screen extent of the axes box
    corners = boxCorners(ax) * R.';
    dx = [min(corners(:,1)), max(corners(:,1))];
    dy = [min(corners(:,2)), max(corners(:,2))];

    % lay the bar out in front of the box, depth sorting beats uistack
    [wBar, wBack] = barPlanes(ax);
    sB.lastZ = [wBar, wBack];

    % pick the unit from 10% of the map width, so that the bar never says
    % 10000 nm - in fixed length mode take it from sB.length instead
    goodValues = [1 2 5 10 15 20 25 50 75 100 125 150 200 500 750]; % Possible values for scale bar length
    if isnan(sB.length)
      [sBLength, sBUnit, factor] = switchUnit(0.1*diff(dx), sB.scanUnit);
      [~,ind] = min(abs(sBLength-goodValues));
      [rulerLength, labelStr] = barOf(goodValues(ind), sBUnit, factor);
    else
      [barLength, sBUnit, factor] = switchUnit(sB.length, sB.scanUnit);
      [rulerLength, labelStr] = barOf(barLength, sBUnit, factor);
    end

    % skip the expensive re-layout when none of its inputs changed
    key = {R, dx, dy, wBar, wBack, rulerLength, labelStr, sB.lineColor, ...
      sB.backgroundColor, sB.backgroundAlpha, sB.location, ...
      rfScreen, sB.refFrameLabels};
    if ~forceLayout && isequal(key, sB.lastLayout)
      sB.setOnTop % newly plotted content may still require restacking
      return
    end
    sB.lastLayout = key;

    % measure the label that is about to be shown, but without a drawnow
    set(sB.txt,'string',labelStr,'position',cP([dx(1),dy(1)]))
    extent = get(sB.txt, 'Extent');

    % what checkGeometry compares against - the measurement this layout is
    % about to be built on, not the fallback that may replace it below
    sB.lastExtent = extent(3:4);

    % data units per pixel, the same along both screen directions of an equal axes
    axPos = getpixelposition(ax);
    s = max(diff(dx)/axPos(3), diff(dy)/axPos(4));

    [textWidth, textHeight] = labelSize;

    % fall back to a size proportional to the map when the extent is not measurable
    bogus = isnan(textHeight) || isnan(textWidth) || ...
      textHeight > 0.4*diff(dy) || textWidth > 0.9*diff(dx);
    if bogus
      textWidth = 0;
      textHeight = 0.05 * diff(dy);
    end
    gap = textHeight/3;

    % the indicator is laid out in screen relative lengths around its own origin
    if showRF
      [rfV, rfF, rfLine, rfLabPos, rfLabStr, rfBox] = ...
        refFrameGeometry(rfScreen, sB.refFrameLabels, textHeight);
      triadWidth  = rfBox(2) - rfBox(1);
      triadHeight = rfBox(4) - rfBox(3);

      % next to the indicator the bar is a round length no wider than it
      if isnan(sB.length) && rulerLength > triadWidth
        [sBLength, sBUnit, factor] = switchUnit(triadWidth, sB.scanUnit);
        [rulerLength, labelStr] = barOf(goodValues(max([1, find(goodValues <= sBLength, 1, 'last')])), ...
          sBUnit, factor);
        set(sB.txt,'string',labelStr)
        if ~bogus, textWidth = labelSize; end
      end
    else
      triadWidth = 0; triadHeight = 0;
    end

    % box position - the location picks which corner of the map the box is
    % anchored to, and it is sized to fit whichever of bar or label is wider
    % the indicator gets a gap above it and twice the gap at its sides
    boxWidth  = max([rulerLength,textWidth,triadWidth + 2*gap*showRF]) + 2*gap;
    if showRF
      boxHeight = 5*gap + textHeight + triadHeight;
    else
      boxHeight = 3*gap + textHeight;
    end

    if any(strcmp(sB.location,{'sw','nw'}))
      boxx = dx(1) + gap;
    else
      boxx = dx(2) - gap - boxWidth;
    end

    if any(strcmp(sB.location,{'sw','se'}))
      boxy = dy(1) + gap;
    else
      boxy = dy(2) - gap - boxHeight;
    end

    % Make bounding box. It goes into the plane behind the bar, which is
    % what puts it underneath everything else drawn here - see barPlanes.
    verts = [boxx, boxy;
      boxx, boxy + boxHeight;
      boxx + boxWidth, boxy + boxHeight;
      boxx + boxWidth, boxy];
    set(sB.shadow,'Vertices', cP(verts,wBack), ...
      'Faces', [1 2 3 4], ...
      'FaceColor', sB.backgroundColor , 'EdgeColor', 'none', ...
      'LineWidth', 1, 'FaceAlpha', sB.backgroundAlpha);

    % update text (string and position were already set above to measure
    % its extent)
    set(sB.txt,...
      'HorizontalAlignment', 'Center',...
      'VerticalAlignment', 'baseline','color',sB.lineColor,...
      'Position', cP([boxx+boxWidth/2,boxy+3*gap]));

    % create line as a patch, centered in the box, in front of the bounding box
    rulerStart = boxx + (boxWidth - rulerLength)/2;
    set(sB.ruler,'Vertices',cP([rulerStart, boxy+gap; ...
      rulerStart, boxy+2*gap; ...
      rulerStart + rulerLength, boxy + 2*gap; ...
      rulerStart + rulerLength, boxy + gap]), ...
      'Faces',[1 2 3 4], 'FaceColor',sB.lineColor, 'FaceAlpha',1);

    % place the indicator centered in its own bounding box, one gap above the label
    if showRF

      originU = boxx + boxWidth/2 - (rfBox(1) + rfBox(2))/2;
      originV = boxy + 4*gap + textHeight - rfBox(3);

      set(sB.rfArrows,'Vertices',mapRF(rfV),'Faces',rfF,...
        'FaceColor',sB.lineColor,'EdgeColor','none','FaceAlpha',1);

      symXY = mapRF(rfLine);
      if isempty(symXY), symXY = NaN(1,size(symXY,2)); end
      set(sB.rfSymbol,'XData',symXY(:,1),'YData',symXY(:,2),...
        'ZData',symXY(:,3:end),'Color',sB.lineColor);

      labXY = mapRF(rfLabPos);
      for k = 1:numel(sB.rfLabels)
        if k <= size(labXY,1)
          set(sB.rfLabels(k),'String',rfLabStr{k},'Position',labXY(k,:),...
            'HorizontalAlignment','center','VerticalAlignment','middle',...
            'Color',sB.lineColor);
        else
          set(sB.rfLabels(k),'String','','Position',[NaN,NaN]);
        end
      end

    else
      set(sB.rfArrows,'Faces',1,'Vertices',cP([NaN NaN]));
      symXY = cP([NaN NaN]);
      set(sB.rfSymbol,'XData',symXY(1),'YData',symXY(2),'ZData',symXY(3:end));
      set(sB.rfLabels,'String','','Position',[NaN,NaN]);
    end

    sB.setOnTop;

    function pos = cP(pos,w)
      % from screen to data coordinates - in a depth sorted axes in the
      % plane of the bar, or the one just behind it for the translucent
      % background
      if nargin < 2, w = wBar; end
      if ~isempty(w), pos(:,3) = w; end
      n = size(pos,2);
      pos = pos * R(1:n,1:n);
    end

    function [w,h] = labelSize
      % the label's footprint on screen, in data units - as a share of the
      % axes, since pixels are those of the paper while the figure is printed
      set(sB.txt,'Units','normalized'); e = get(sB.txt,'Extent'); set(sB.txt,'Units','data');
      w = s*axPos(3)*e(3); h = s*axPos(4)*e(4);
    end

    function pos = mapRF(pos)
      % from screen relative indicator coordinates to data coordinates
      pos = cP(pos + [originU, originV]);
    end

  end

end

end

function [rulerLength, labelStr] = barOf(len, unit, factor)
% the ruler in data units and its label
if strcmpi(unit,'um'), unit = '$\mu$m'; end
rulerLength = len * factor;
labelStr = ['\rm{\textbf{' num2str(len) ' ' unit '}}'];
end

function [w, wBack] = barPlanes(ax)
% The depth the scale bar is laid out at - both empty as long as the axes
% draws in child order, which is the case for a plain flat map.
%
% Then the bar needs no depth at all: MATLAB draws the children in order,
% so the background box, created first, ends up behind the bar and the
% arrows all by itself. Giving the bar a third coordinate in that
% situation would do active harm - it makes the axes three dimensional,
% MATLAB switches SortMethod from 'childorder' to 'depth', and from then
% on the whole map is rendered by depth. Among other things the box, being
% transparent, is then composited over the opaque bar and arrows lying at
% the same depth and dims them.
%
% Once the axes really is depth sorted - because something with a z extent
% was plotted on top of the map, crystal shapes say, or the map is seen
% from anywhere but along z - child order no longer decides anything and
% the bar has to place itself in depth:
%
%  w     - the corner of the axes box closest to the camera, so that
%          nothing can be drawn in front of the bar. Read from the camera
%          rather than from the plotting convention, since it is the
%          camera that decides the depth order.
%  wBack - just behind it, for the translucent background box, which has to
%          be separated from the opaque graphics it sits behind for the
%          reason above. One thousandth of the depth of the box is enough
%          for the depth buffer to tell the two planes apart, and little
%          enough that nothing else fits in between.

% the switch to depth sorting follows a view change only at the next
% render, so a view off the z axis counts as depth sorted already
camDir = ax.CameraPosition - ax.CameraTarget;
if strcmp(ax.SortMethod,'childorder') && norm(camDir(1:2)) < 1e-6*norm(camDir)
  w = []; wBack = [];
  return
end

d = boxCorners(ax) * camDir.' / norm(camDir);
w = max(d); wBack = w - 1e-3*(max(d) - min(d));

end

function c = boxCorners(ax)
% the eight corners of the axes box
[i,j,k] = ndgrid(1:2);
lims = [xlim(ax); ylim(ax); zlim(ax)];
c = [lims(1,i(:)); lims(2,j(:)); lims(3,k(:))].';
end
