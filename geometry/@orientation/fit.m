function ori = fit(varargin)
% define a (mis)orientation by fitting pairs of vectors
%
% Description
% Define an orientation that maps the directions u onto the directions v
%
% Syntax
%   ori = orientation.fit(u,v)
%
% Input
%  u, v - @Miller @vector3d
%  CS - @crystalSymmetry
%  SS - @specimenSymmetry
%
% Output
%  ori - @orientation
% 
% Example
% 1) Fit an orientation matching crystal direction h_a being parallel to 
% specimen direction r_a and crystal direction h_b parallel to specimen 
% direction r_b.
%
% cs = crystalSymmetry('mmm')
% h_a = Miller(1,0,0,cs)
% h_c = Miller(0,0,1,cs)
% r_a = vector3d(1.03, -0.05, 0.02)
% r_c = vector3d(0.01 ,1.0, 1.05)
% ori = orientation.fit([h_a h_c],[r_a r_c])
%
%
% 2) Fit a misorientation approximated by h1a being roughly parallel to h2a
% h1b being roughly parallel to h2b.
%
% cs1 = crystalSymmetry('422',[2.3 2.3 4])
% cs2 = crystalSymmetry('m-3m')
% h1a = Miller(0,-2,1,cs1)
% h1b = Miller(-2,0,1,cs1,'uvw')
% h2a = Miller(0,1,2,cs2)
% h2b = Miller(1,2,2,cs2,'usw') 
% mori = orientation.fit([h1a h1b],[h2a h2b])


% See also
% orientation/orientation orientation/byMiller orientation/byAxisAngle
% orientation/byEuler orientation.map

% find and remove symmetries
args  = cellfun(@(s) isa(s,'symmetry'),varargin,'uniformoutput',true);
sym = varargin(args);
varargin(args) = [];
   
ori = orientation(rotation.fit(varargin{:}));
        
if isa(varargin{1},'Miller')
  ori.CS = varargin{1}.CS; 
  if ~isempty(sym), ori.SS = sym{1}; end
else
  if ~isempty(sym), ori.CS = sym{1}; end
end

if isa(varargin{2},'Miller'), ori.SS = varargin{2}.CS; end

if length(sym) == 2
  ori.CS = sym{1};
  ori.SS = sym{2};
end
    
end
