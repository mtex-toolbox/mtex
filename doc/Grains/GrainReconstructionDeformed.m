%% Grain Reconstruction in Deformed Microstructures
%
%%
% A threshold angle rests on one assumption: that a misorientation between
% two neighbouring pixels means the same thing everywhere on the map. A
% single threshold then separates "inside a grain" from "across a grain
% boundary". In a heavily deformed material this assumption fails from both
% sides. Inside a grain the lattice is bent, and small neighbour-to-neighbour
% changes accumulate to tens of degrees across it. Between two grains, or
% two subgrains, the misorientation may be below any threshold one would
% call high angle.
%
% This page shows two ways out: closing the subgrain boundaries a threshold
% leaves open, and fast multiscale clustering, which needs no threshold. It
% assumes the criteria of <GrainReconstructionAdvanced.html Grain Boundary
% Criteria>.
%
% We use an austenitic steel deformed in situ. It was indexed by spherical
% pattern matching rather than by the Hough transform. Its orientation noise
% is about 0.1 degree, roughly one order of magnitude below that of a
% typical Hough-indexed map, so the deformation substructure is resolved.

plottingConvention.default('y↓→x');
mtexdata EMSphinx silent

% the deformed austenite
ebsd = ebsd('Iron fcc');

plot(ebsd,'ipfz')

%%
% The colour gradients within the elongated grains show the bent lattice. We
% zoom into a smaller region to see what a threshold makes of it.

region = [40 30 80 60];
ebsd = ebsd(inpolygon(ebsd,region));

plot(ebsd,'ipfz')

%% A threshold angle
%
% We reconstruct the region with a threshold of 10 degrees and of 0.5
% degrees.

threshold = [10 0.5];
newMtexFigure('layout',[1,2])
for k = 1:2
  if k > 1, nextAxis, end
  grains = smoothBoundary(calcGrains(ebsd,'angle',threshold(k)*degree,'minPixel',10));
  plot(ebsd,'ipfz','micronbar','off')
  hold on
  plot(grains.boundary,'linewidth',1.5)
  hold off
  mtexTitle(['$' num2str(threshold(k)) '^{\circ}$'])
end

%%
% At 10 degrees, several low-angle boundaries visible as colour steps carry
% no black line. At 0.5 degrees the threshold cuts through the bent lattice
% inside the grains, and the dense black lines follow contours of the smooth
% orientation field rather than boundaries. No threshold in between draws
% all the boundaries and only those.

%% Subgrain boundaries that stop inside a grain
%
% At 1.5 degrees most subgrain boundaries are found. Many of them, however,
% end inside a grain. Where a boundary fades, its misorientation is spread
% over two pixel steps, each below the threshold, so the pixels on either
% side stay connected around its end. The segments of such a boundary are
% kept as inner boundaries, |grains.innerBoundary|, which we draw in red.

grains = smoothBoundary(calcGrains(ebsd,'angle',1.5*degree,'minPixel',10));

plot(ebsd,'ipfz')
hold on
plot(grains.boundary,'linewidth',1.5)
plot(grains.innerBoundary,'linewidth',1.5,'lineColor','red')
hold off

%%
% The two long red lines on the left cross whole grains and stop just short
% of a boundary. The option |'closeInnerBoundary'| continues every inner
% boundary from its open end along the cell edges to the next boundary. Of
% the possible paths it takes the short one with large misorientation. The
% parts of a grain cut apart this way become grains of their own when at
% least half of the boundary between them is inner boundary, the rest being
% the closing, and when each of them has at least |minPixel| pixels.

grains = smoothBoundary(calcGrains(ebsd,'angle',1.5*degree,'minPixel',10, ...
  'closeInnerBoundary'));

plot(ebsd,'ipfz','micronbar','off')
hold on
plot(grains.boundary,'linewidth',1.5)
plot(grains.innerBoundary,'linewidth',1.5,'lineColor','red')
hold off

%%
% The long line at the far left now separates two grains, and so do several
% shorter ones. A red line stays open when no short path of large
% misorientation leads to another boundary, or when most of the boundary
% its closing would draw is new. The segments that close a gap are drawn by the algorithm, not
% measured: they are the segments of |grains.boundary| whose misorientation
% angle is below the threshold.

%% How much of a boundary may be drawn
%
% The share of inner boundary that a separation needs is the value of the
% option. The default 0.5 accepts a closing only if it is shorter than the
% inner boundary it completes. A share of 0.35 accepts a closing nearly
% twice as long as the inner boundary.

grains = smoothBoundary(calcGrains(ebsd,'angle',1.5*degree,'minPixel',10, ...
  'closeInnerBoundary',0.35));

plot(ebsd,'ipfz','micronbar','off')
hold on
plot(grains.boundary,'linewidth',1.5)
plot(grains.innerBoundary,'linewidth',1.5,'lineColor','red')
hold off

%%
% The region now holds 70 grains instead of 65. The grains that are split
% are small ones among the fine grains in the lower middle, the largest a
% grain of 238 pixels that becomes two of 156 and 82 pixels. A low share
% trusts more of the drawn boundary, and at 0 every closing separates that
% leaves at least |minPixel| pixels on either side. Choose the share by
% looking at the grains it splits, and report it with the threshold.

%% Fast multiscale clustering
%
% The other way out is to stop asking about pixel pairs in isolation. Fast
% multiscale clustering, <gbcFMC.gbcFMC.html |gbcFMC|>, builds a hierarchy
% of progressively coarser pixel aggregates. It fits the lattice gradient
% within each aggregate. It then compares the residual misorientation between
% aggregates with their internal orientation spread. A 1 degree step between
% two uniform aggregates can therefore be a boundary, while a comparable step
% explained by bending within one grain is not.
%
% The option |'fmc'| selects this criterion. Its value |cmaha| controls how
% sharply an unexpected residual misorientation suppresses the coupling
% between two aggregates. Larger values return more grains.

cmaha = [0.5 1.5];
newMtexFigure('layout',[1,2])
for k = 1:2
  if k > 1, nextAxis, end
  grains = smoothBoundary(calcGrains(ebsd,'fmc',cmaha(k),'minPixel',10));
  plot(ebsd,'ipfz','micronbar','off')
  hold on
  plot(grains.boundary,'linewidth',1.5)
  hold off
  mtexTitle(['cmaha = ' num2str(cmaha(k))])
end

%%
% At |cmaha = 0.5| the low-angle boundaries missed by the 10 degree threshold
% appear, without the contours of the 0.5 degree threshold. At 1.5 more of
% the substructure is resolved, including the dislocation cells that carry
% the deformation.
%
% Finally, we apply the same reconstruction to the full map. FMC clusters
% each phase as a whole, which is why this takes a few seconds. The
% |'verbose'| flag prints how far the hierarchy coarsened and the scales
% from which the final grains were read.

mtexdata EMSphinx silent
ebsd = ebsd('Iron fcc');

grains = calcGrains(ebsd,'fmc',1.5,'minPixel',10,'verbose');
grains = smoothBoundary(grains);

plot(ebsd,'ipfz')
hold on
plot(grains.boundary)
hold off

%% Choosing a method
%
% A threshold with |'closeInnerBoundary'| keeps the meaning of the threshold
% angle: every measured boundary is above it, and only the closing segments
% are drawn. Fast multiscale clustering needs no angle but a |cmaha|, whose
% effect is best judged on the map. In both cases, repeat the reconstruction
% over defensible nearby settings before treating a grain count or size
% distribution as measured.

%% References
%
% * C. McMahon, B. Soe, A. Loeb, A. Vemulkar, M. Ferry, and L. Bassman,
% <https://doi.org/10.1016/j.ultramic.2013.04.009 Boundary identification in
% EBSD data with a generalization of fast multiscale clustering>,
% _Ultramicroscopy_ 133 (2013), 16--25. This paper introduces the criterion
% behind |gbcFMC|.
% * R. Hielscher, F. Bartel, and T. B. Britton,
% <https://doi.org/10.1016/j.ultramic.2019.112836 Gazing at crystal balls:
% Electron backscatter diffraction pattern analysis and cross correlation on
% the sphere>, _Ultramicroscopy_ 207 (2019), 112836. This paper describes
% the spherical indexing of the deformed steel map. For a direct precision
% comparison with Hough indexing, see G. Sparks et al., _Ultramicroscopy_
% 222 (2021), 113187,
% <https://doi.org/10.1016/j.ultramic.2020.113187 doi:10.1016/j.ultramic.2020.113187>.

%% Next
%
% <GrainReconstructionMCL.html Markovian Clustering> continues on the same
% steel region and lets the fractional weights of a soft criterion
% influence the grouping itself. The boundaries inside grains are developed
% in <SubGrainBoundaries.html Subgrain Boundaries>.

%#ok<*NASGU>
