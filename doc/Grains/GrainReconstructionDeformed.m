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
% This page first closes the subgrain boundaries that a threshold leaves
% open. It then turns to a noisy map, where a threshold works again after
% denoising, and where fast multiscale clustering needs no threshold at
% all. It assumes the criteria of <GrainReconstructionAdvanced.html Grain
% Boundary Criteria>.
%
% We use an austenitic steel deformed in situ. It was indexed by spherical
% pattern matching rather than by the Hough transform. Its orientation noise
% is about 0.1 degree, roughly one order of magnitude below that of a
% typical Hough-indexed map, so the deformation substructure is resolved.

plottingConvention.default('y↓→x');
mtexdata EMSphinx silent
region = [40 30 80 60];
ebsd = ebsd(inpolygon(ebsd,region));

plot(ebsd,'ipfz')

%%
% The colour gradients within the elongated grains show the bent lattice.

%% A threshold angle
%
% We compare the reconstructions with a threshold of 10 degrees and of 0.5
% degrees.

threshold = [10 0.5];
newMtexFigure('layout',[1,2])
for k = 1:2

  nextAxis(k)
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
% kept as inner boundaries, |grains.innerBoundary|. We draw them in red on
% the kernel average misorientation, the more opaque the larger their
% misorientation angle.

[grains, ebsd] = calcGrains(ebsd,'angle',1.5*degree,'minPixel',10);
grains = grains.smoothBoundary;

plot(ebsd,ebsd.KAM,'micronbar','off')
hold on
plot(grains.boundary,'lineWidth',2)
plot(grains.innerBoundary,'linewidth',2,'LineColor','r',...
  'edgeAlpha',grains.innerBoundary.misorientation.angle / (3*degree))
hold off


%%
% The two long red lines on the left cross whole grains and stop just short
% of a boundary. Beyond their ends they continue as bright lines of the
% kernel average misorientation, below the threshold. The option
% |'closeInnerBoundary'| continues every inner boundary from its open end
% along the cell edges to the next boundary. Of the possible paths it takes
% one that is short, keeps the direction of the boundary and runs along
% edges whose misorientation is larger than that of the edges next to them,
% that is, along such a bright line.
%
% The parts of a grain cut apart this way become grains of their own when
% enough of the boundary between them is certain. An inner boundary counts
% in full. A segment of the closing counts by how far its misorientation
% exceeds that of its surroundings, relative to the threshold: a segment on
% a pronounced line counts nearly in full, a segment through a region that
% is bent evenly counts nothing. The two parts are separated when this
% share reaches 0.4 of the length of their common boundary and each of them
% has at least |minPixel| pixels.
%
% The next plot shows the result on the kernel average misorientation.
% Boundaries that the closing has added are white.

grainsClosed = calcGrains(ebsd,'angle',1.5*degree,'minPixel',10,'closeInnerBoundary');
grainsClosed = grainsClosed.smoothBoundary;

plot(ebsd,ebsd.KAM,'micronbar','off')
hold on
plot(grainsClosed.boundary,'linewidth',3,'LineColor','white')
plot(grains.boundary,'linewidth',3)
plot(grains.innerBoundary,'linewidth',1.5,'lineColor','red',...
  'edgeAlpha',grains.innerBoundary.misorientation.angle / (3*degree))
hold off

%%
% The region now holds 80 grains instead of 45, and about a quarter of the
% inner boundary remains. Both long lines on the left separate two grains,
% and the large grain in the middle is divided along its curved inner
% boundaries. A red line stays open when no path along a line of raised
% misorientation leads to another boundary, or when too much of the
% boundary its closing would draw is uncertain. The segments that close a
% gap are drawn by the algorithm, not measured: they are the segments of
% |grains.boundary| whose misorientation angle is below the threshold, here
% 8 percent of the boundary between the grains.

%% How much of a boundary may be drawn
%
% The share that a separation needs is the value of the option. At the
% default 0.4, a closing whose segments count nothing may be one and a half
% times as long as the inner boundary it completes. At 0.8 it may be a
% quarter as long, so that longer gaps are closed only along a pronounced
% line. Together with a larger |minPixel|, which keeps small parts with
% their neighbour, this gives a more cautious reconstruction.

grainsClosed = calcGrains(ebsd,'angle',1.5*degree,'minPixel',16, 'closeInnerBoundary',0.8);
grainsClosed = grainsClosed.smoothBoundary;

plot(ebsd,'ipfz','micronbar','off')
hold on
plot(grainsClosed.boundary,'linewidth',3.5,'LineColor','k')
hold off

%%
% The region holds 54 grains, against 43 without closing, and 3 percent of
% the boundary between them is drawn. The two long lines on the left and
% the curved boundaries of the large grain in the middle still separate,
% since most of their length is measured. What is no longer separated are
% the short stretches of inner boundary among the fine grains in the lower
% middle and in the large grain on the right. A low share trusts more of
% the drawn boundary, and at 0 every closing separates that leaves at least
% |minPixel| pixels on either side. Choose the share by looking at the
% grains it splits, and report it with the threshold.

%% Noisy maps
%
% The orientation noise of this map, about 0.1 degree, is well below the
% misorientation of most subgrain boundaries. A Hough-indexed map carries
% several tenths of a degree. We simulate a map whose noise is comparable
% to the misorientation of the subgrain boundaries by turning every pixel
% of the region by a random rotation of up to 2 degrees, 1.5 degrees on
% average. Between two neighbouring pixels the noise alone then amounts to
% at most 4 degrees. We first reconstruct the noisy map with a threshold of
% 4 degrees and the cautious setting from above.

ebsdNoisy = ebsd;
ebsdNoisy.rotations = rotation.rand(size(ebsd),'maxAngle',2*degree) .* ebsd.rotations;

grainsClosed = calcGrains(ebsdNoisy,'angle',4*degree,'minPixel',16, 'closeInnerBoundary',0.8);
grainsClosed = grainsClosed.smoothBoundary;

plot(ebsdNoisy,'ipfz','micronbar','off')
hold on
plot(grainsClosed.boundary,'linewidth',3.5,'LineColor','k')
hold off

%%
% Above the noise, the threshold finds the boundaries between the grains.
% It misses every subgrain boundary below 4 degrees: the two long lines on
% the left are gone, and of the curved boundaries in the large grain in the
% middle only a part remains.
%
% At 1.5 degrees, the threshold that resolves them on the clean map, the
% reconstruction fails.

grainsClosed = calcGrains(ebsdNoisy,'angle',1.5*degree,'minPixel',16, 'closeInnerBoundary',0.8);
grainsClosed = grainsClosed.smoothBoundary;

plot(ebsdNoisy,'ipfz','micronbar','off')
hold on
plot(grainsClosed.boundary,'linewidth',3.5,'LineColor','k')
hold off

%%
% Three in four pairs of neighbouring pixels now differ by more than 1.5
% degrees. The threshold isolates nearly every pixel, |minPixel| removes
% them, and only a few clumps of pixels whose noise happens to agree
% remain as grains. None of the boundaries of the clean map is found.
%
% A filter that removes the noise but keeps the steps at the boundaries
% makes the threshold work again. The <l1TVFilter.l1TVFilter.html
% |l1TVFilter|> permits jumps in the orientation field, so it preserves a
% subgrain boundary while it smooths the pixels on either side; see
% <EBSDDenoising.html Denoising Orientation Maps>. We reconstruct the
% filtered map with a pair of thresholds, |[1.5 2]*degree|: neighbouring
% pixels separate above 2 degrees, and steps between 1.5 and 2 degrees are
% kept as inner boundaries, which the closing continues.

ebsdSmooth = smooth(ebsdNoisy,l1TVFilter);

grainsClosed = calcGrains(ebsdSmooth,'angle',[1.5 2]*degree,'minPixel',16, 'closeInnerBoundary',0.8);
grainsClosed = grainsClosed.smoothBoundary;

plot(ebsdSmooth,'ipfz','micronbar','off')
hold on
plot(grainsClosed.boundary,'linewidth',3.5,'LineColor','k')
hold off

%%
% The filtered map shows the colour gradients of the clean map again. The
% reconstruction comes close to the cautious setting on the clean map: the
% large grain in the middle is divided along its curved boundaries, and the
% fine grains in the lower middle are separated much as there. The two long
% lines on the left are found only in part, and which part depends on the
% noise. The filter leaves part of the noise: one pixel in twenty still
% differs from the clean map by more than 1.2 degrees.

%% Fast multiscale clustering
%
% Another way to reconstruct deformed grains from noisy data is to stop
% asking about pixel pairs in isolation. Fast multiscale clustering,
% <gbcFMC.gbcFMC.html |gbcFMC|>, builds a hierarchy of progressively
% coarser pixel aggregates. It fits the lattice gradient within each
% aggregate. It then compares the residual misorientation between
% aggregates with their internal orientation spread. A 1 degree step
% between two uniform aggregates can therefore be a boundary, while a
% comparable step explained by bending within one grain is not.
%
% The option |'fmc'| selects this criterion. Its value |cmaha| controls how
% sharply an unexpected residual misorientation suppresses the coupling
% between two aggregates. Larger values return more grains.

grains = calcGrains(ebsdNoisy,'fmc',1.5,'minPixel',10);
grains = grains.smoothBoundary;

plot(ebsdNoisy,'ipfz','micronbar','off')
hold on
plot(grains.boundary,'linewidth',3)
hold off
mtexTitle('cmaha = 1.5')

%%
% Applied to the noisy map directly, fast multiscale clustering finds the
% boundaries between the grains, including the low-angle ones the 10
% degree threshold misses, but only part of the subgrain boundaries. On
% the clean map the same |cmaha| returns far more grains, so the noise
% hides part of the substructure. A larger |cmaha| recovers some of it.

grains = calcGrains(ebsdNoisy,'fmc',3,'minPixel',10);
grains = grains.smoothBoundary;

plot(ebsdNoisy,'ipfz','micronbar','off')
hold on
plot(grains.boundary,'linewidth',3)
hold off
mtexTitle('cmaha = 3')

%%
% At |cmaha = 3| the curved boundary at the top of the large grain in the
% middle appears, and the magenta grain at the top is divided. Which of
% the weaker boundaries are found changes with the noise, so another run
% of this page draws a somewhat different set.

%% Choosing a method
%
% * Subgrain boundaries whose misorientation is clearly above the noise:
% a threshold with |'closeInnerBoundary'|. It keeps the meaning of the
% threshold angle: every measured boundary is above it, and only the
% closing segments are drawn. On maps with known subgrains it recovers them
% better than fast multiscale clustering.
% * Subgrain boundaries whose misorientation is comparable to the noise:
% denoise with the |l1TVFilter| first and then use a threshold with
% |'closeInnerBoundary'|, or apply fast multiscale clustering to the noisy
% map. The two do about equally well.
% * Walls whose misorientation lies below the noise, and lamellae a few
% pixels wide: fast multiscale clustering. It compares aggregates of pixels
% rather than single pairs, and so detects steps that no pixel pair shows.
% Denoising brings out only part of them.
%
% Fast multiscale clustering needs no angle but a |cmaha|, whose best value
% changes from map to map and is best judged on the map. In every case,
% repeat the reconstruction over defensible nearby settings before treating
% a grain count or size distribution as measured.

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
% The boundaries inside grains are developed in <SubGrainBoundaries.html
% Subgrain Boundaries>. <EBSDDenoising.html Denoising Orientation Maps>
% compares the filters.

%#ok<*NASGU,*NOPTS>
