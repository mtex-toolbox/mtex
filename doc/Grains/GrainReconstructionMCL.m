%% Grain Reconstruction by Markovian Clustering
%
%%
% This page builds on the three reconstruction steps introduced in
% <GrainReconstruction.html Grain Reconstruction> and the weighted criteria
% from <GrainReconstructionAdvanced.html Grain Boundary Criteria>.
% A pixel graph has one node for each EBSD measurement and an edge between
% neighbouring spatial cells. The edge weight measures how strongly the
% criterion connects the two measurements.
%
% A phase change always receives zero connectivity. The reconstructed grains
% therefore remain phase-homogeneous, whichever clustering method reads the
% graph.
%
% By default, |calcGrains| takes the connected components of the pairs with
% positive connectivity. Two pixels then end up in the same grain whenever
% any chain of connected pairs leads from one to the other. That chain may be
% long and only weakly connected to the regions at either end.
%
% Markov clustering (MCL) reads the weighted graph differently. It simulates
% random walks by alternating two operations. Expansion squares the
% transition matrix, so it considers two-step walks. Inflation raises every
% transition probability to a power |p| and renormalises each column. This
% favours paths on which flow is already strong and suppresses weak links.
% Repetition leaves flow circulating within regions that the walk rarely
% leaves, and those regions become grains.
%
% The option |'mcl'| selects this clustering step. Its value is the pair
% |[inflationPower maxIt]|. MCL does not accept a requested number of grains;
% the inflation power controls the granularity of the result.

%% A criterion with something to say
%
% MCL acts on edge weights, so a graded criterion gives it more evidence than
% a hard yes-or-no threshold. An unweighted graph can still be split by its
% topology, but equal nonzero weights do not describe which orientation links
% are weaker than others.
%
% We demonstrate the distinction on the deformed austenite in the |EMSphinx|
% data set. This is the same region used for the threshold and
% <gbcFMC.gbcFMC.html |gbcFMC|> comparison in
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures>.

plottingConvention.default('y↓→x');
mtexdata EMSphinx silent

ebsd = ebsd('Iron fcc');
ebsd = ebsd(inpolygon(ebsd,[40 30 80 60]));

grainsHard = calcGrains(ebsd,'angle',10*degree,'minPixel',10);
grainsHard = smoothBoundary(grainsHard);

plot(ebsd,'ipfz')
hold on
plot(grainsHard.boundary,'lineWidth',4)
hold off
title('Hard threshold')

%%
% The black lines are the baseline reconstruction. Notice the broad colour
% gradients inside grains and the low-angle boundaries that a 10 degree
% threshold cannot detect.

grainsHardMCL = calcGrains(ebsd,'mcl',[1.2 4],...
  'angle',10*degree,'minPixel',10);
grainsHardMCL = smoothBoundary(grainsHardMCL);

hold on
plot(grainsHardMCL.boundary,'lineWidth',3,'lineColor','white')
hold off
title('Hard threshold + MCL')

%%
% The white MCL boundaries lie over the black baseline boundaries, and both
% methods return the same 19 grains on this map. Here the binary criterion
% has not given MCL useful boundary-strength information.
%
% The soft threshold <gbcSoft.html |gbcSoft|> supplies that information. Its
% connectivity falls gradually around the threshold instead of jumping. The
% option |'soft'| takes the pair |[angle width]|.

grainsSoft = calcGrains(ebsd,'soft',[1 0.5]*degree,'minPixel',10);
grainsSoft = smoothBoundary(grainsSoft);

hold on
plot(grainsSoft.boundary,'lineWidth',1,'lineColor','gray')
hold off
title('Soft threshold without MCL')

%%
% The gray lines show what the soft criterion does by itself. Connected
% components only ask whether an edge weight is positive, so this use of a
% soft threshold mainly shifts the effective cutoff. The gradual weights
% become informative when MCL uses their relative strengths. The shift alone
% raises the count from 19 to 40 grains.

grainsSoftMCL = calcGrains(ebsd,'mcl',[1.2 4],...
  'soft',[1 0.5]*degree,'minPixel',10);
grainsSoftMCL = smoothBoundary(grainsSoftMCL);

plot(ebsd,'ipfz')
hold on
plot(grainsSoftMCL.boundary,'lineWidth',3)
hold off
title('Soft threshold + MCL')

%%
% The low-angle boundaries of the deformed grains are now found, while the
% bent lattice inside them is not cut into dense contours. A hard threshold
% low enough to reach those boundaries does produce them: at half a degree
% the same region shatters into 214 grains, against the 45 returned here.
% The important change is not the nominal angle but the pairing of graded
% connectivity with global clustering.

%% The inflation power
%
% Of the two MCL parameters, the inflation power is the one to tune. It sets
% how sharply the walk is forced onto its likely paths. A larger value
% generally breaks the graph into more and smaller clusters.

p = [1.1 1.4 1.8 2.2];
newMtexFigure('layout',[2,2])
for k = 1:4
  if k > 1, nextAxis, end
  grains = calcGrains(ebsd,'mcl',[p(k) 4],...
    'soft',[1 0.5]*degree,'minPixel',10);
  plot(ebsd,'ipfz','micronbar','off')
  hold on
  plot(smoothBoundary(grains).boundary,'lineWidth',2)
  hold off
  mtexTitle(['p = ' num2str(p(k))])
end

%%
% A larger power splits a few more small grains off, mostly in the lower
% middle of the map, while the large grains keep their boundaries. Judge
% the boundaries rather than the number of grains, because a finer
% partition is not automatically a more physical one.
%
% The second parameter limits the number of MCL iterations and defaults to
% 4. At a small inflation power more iterations change little and cost a
% great deal, because the transition matrix fills in as the walk expands.
% At p = 1.2, eight iterations take ten times as long as four and return
% one grain more. At p = 2.2 the walk collapses onto clusters of one or two
% pixels after five iterations. |'minPixel'| then removes them all, and
% eight iterations leave almost no pixel of the map in a grain.

%% When to use it
%
% MCL is a global clustering step. It does not decide from one pixel pair in
% isolation, but from how the weighted graph hangs together. This is useful
% in deformed material, where no single threshold angle separates every
% physical boundary without also cutting through bent lattices.
%
% MCL is not the only global approach in MTEX. The criterion
% <gbcFMC.gbcFMC.html |gbcFMC|> reaches a comparable segmentation of this
% map and needs no threshold angle. See
% <GrainReconstructionDeformed.html Grain Reconstruction in Deformed
% Microstructures> for that route.
%
% MCL remains the more flexible option. It clusters the weights produced by
% <gbcSoft.html |gbcSoft|>, <gbcCustom.html |gbcCustom|>, or a criterion of
% your own without needing to know what those weights mean. Since expansion
% can make the sparse transition matrix much denser, test the method on a
% representative subregion before applying it to a large map.

%% References
%
% * S. van Dongen, "Graph clustering via a discrete uncoupling process",
% _SIAM Journal on Matrix Analysis and Applications_ 30 (2008), 121-141,
% <https://doi.org/10.1137/040608635 doi:10.1137/040608635>. This paper
% defines the expansion and inflation operations used by MCL.
%
% * F. Bachmann, R. Hielscher and H. Schaeben, "Grain detection from 2d and
% 3d EBSD data - Specification of the MTEX algorithm", _Ultramicroscopy_ 111
% (2011), 1720-1733,
% <https://doi.org/10.1016/j.ultramic.2011.08.002 doi:10.1016/j.ultramic.2011.08.002>.
% This paper describes the spatial graph from which MTEX reconstructs grains.

%#ok<*NASGU>
%#ok<*NOPTS>
