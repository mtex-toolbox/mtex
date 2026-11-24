%% Parent Beta Reconstruction by Energy Minimisation
%
% This page reconstructs the former beta grains of a titanium alloy from a
% nearly complete alpha-phase EBSD map, as
% <TiBetaReconstruction.html Parent Beta Reconstruction> does through the
% variant graph.
% Here the parent grains are the minimum of an energy of the child grains,
% the method of <MaParentGrainReconstruction2.html Reconstruction with Twins>.
% Beta titanium is reconstructed without twins, so the first step alone
% finds the parent grains.

mtexdata alphaBetaTitanium

% Plot the measured alpha phase with inverse pole figure colours.
plot(ebsd('Ti (alpha)'),'ipfz','figSize','large')

%%
% Groups of alpha regions with related colours form larger blocks, the
% former beta grains.
% Colour alone does not decide which regions came from the same beta grain.

%% Set the parent-to-child relationship
%
% The Burgers orientation relationship (OR) aligns a beta $(110)$ plane
% with an alpha $(0001)$ plane and a beta $[1\bar{1}1]$ direction with an
% alpha $[\bar{2}110]$ direction.
% Through it every alpha grain has six candidate beta orientations, one
% for each variant.

beta2alpha = orientation.Burgers(...
  ebsd('Ti (beta)').CS,ebsd('Ti (alpha)').CS);

%% Segment the child grains
%
% A grain is a phase-homogeneous, spatially connected region of EBSD pixels.
% The small threshold of 1.5 degrees keeps alpha regions from different beta
% grains apart.
% The energy below counts the length of boundaries, so they are smoothed
% first.

[grains,ebsd] = calcGrains(ebsd,'threshold',1.5*degree);
grains = smoothBoundary(grains);

job = parentGrainReconstructor(ebsd,grains);
job.p2c = beta2alpha

%% Parent grains as the minimum of an energy
%
% <parentGrainReconstructor.calcParentFromEnergy.html
% |calcParentFromEnergy|> partitions the alpha grains into connected
% families and gives each family one beta orientation, its *host*.
% A child grain fits its host when one of its six candidates lies close
% to it; the angle between the two is the *misfit* of the child grain.
% The partition balances two costs.
% Every child grain pays for its misfit, weighted by its area.
% Every family pays for the length of its boundary.
%
% A family of austenite holds a host and its annealing twins.
% The option |'twin',[]| leaves the twins out, so a family here is one
% beta grain.

job.calcParentFromEnergy('twin',[])

numFamilies = numel(job.familyHost)

%%
% Nothing has been transformed yet.
% We colour every alpha grain by the beta orientation of its family and
% draw the boundaries between families.

ipfKey = ipfColorKey(job.csParent);
ipfKey.ipfDirection = vector3d.Y;

childGrains = job.grains(job.isChild);
family = job.familyId(job.isChild);
plot(childGrains,ipfKey.orientation2color(job.familyHost(family)),...
  'figSize','large')

familyOf = zeros(max(job.grains.id),1);
familyOf(childGrains.id) = family;
gB = childGrains.boundary('Ti (alpha)','Ti (alpha)');
gB = gB(familyOf(gB.grainId(:,1)) ~= familyOf(gB.grainId(:,2)));

hold on
plot(gB,'lineWidth',2,'lineColor','w')
hold off

%%
% The white boundaries outline the beta grains.
% They follow the edges of the alpha blocks visible in the first map.

%% The scale of the misfit
%
% A misfit below 2 degrees costs nothing, and from 5 degrees on the cost
% stays constant.
% Both limits are scaled by a factor |k| measured on the map, the median
% misfit of the alpha grains of families holding three variants or more,
% over 1.6 degrees.

k = job.familyScale

%%
% The alpha grains of this map fit the Burgers OR closely, so |k| is well
% below one and the limits shrink accordingly.

%% Transform and merge
%
% <parentGrainReconstructor.calcTwinsFromEnergy.html
% |calcTwinsFromEnergy|> transforms every alpha grain to the beta
% orientation that its own variant predicts, the candidate nearest the
% host of its family.
% <parentGrainReconstructor.mergeSimilar.html |mergeSimilar|> then merges
% the neighbouring grains of one family into one beta grain.
% Its orientation is the mean of the orientations of its alpha grains.

job.calcTwinsFromEnergy
job.mergeSimilar

plot(job.parentGrains,ipfKey.orientation2color(...
  job.parentGrains.meanOrientation),'figSize','large')

%%
% The small specks inside the large grains are the measured beta grains of
% the map, a few pixels each.

%% Merge small inclusions
%
% An inclusion is a grain entirely enclosed by another grain.
% <parentGrainReconstructor.mergeInclusions.html |mergeInclusions|> merges
% inclusions of at most 10 pixels into their surrounding parent grains.

job.mergeInclusions('maxSize',10)

plot(job.parentGrains,ipfKey.orientation2color(...
  job.parentGrains.meanOrientation),'figSize','large')

%% Reconstruct a parent orientation at every pixel
%
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> assigns
% a beta orientation to every transformed alpha pixel.
% Its property |fit| is the angle between the measured alpha orientation
% and the variant that the reconstructed beta grain predicts.

parentEBSD = job.calcParentEBSD;

fitDegree = parentEBSD('Ti (Beta)').fit ./ degree;
fitQuantiles = quantile(fitDegree(~isnan(fitDegree)),[0.5 0.9 0.99])

plot(parentEBSD,parentEBSD.fit ./ degree,'figSize','large')
mtexColorbar
setColorRange([0,5])
mtexColorMap('LaboTeX')

hold on
plot(job.grains.boundary,'lineWidth',2)
hold off

%%
% The median misfit is 1.17 degrees, 90% of the pixels lie below 2.08
% degrees and 99% below 4.86 degrees.
% Larger misfits collect in one small grain on the right, between two large
% ones, and not along the boundaries of the beta grains.

%% Compare reconstructed boundaries with the child map
%
% The final plot returns to the measured alpha orientations.
% White lines show the smoothed boundaries of the beta grains.

plot(ebsd('Ti (Alpha)'),'ipfz','figSize','large')

hold on
parentGrains = smoothBoundary(job.parentGrains);
plot(parentGrains.boundary,'lineWidth',3,'lineColor','White')
hold off

%%
% The white boundaries enclose the alpha blocks that the first map only
% hinted at by colour.

%% References
%
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction
% from partially or fully transformed microstructures in MTEX>, _Journal
% of Applied Crystallography_ 55 (2022), 180-194, defines the generic MTEX
% reconstruction framework and the |parentGrainReconstructor| class.
% * H. Isack and Y. Boykov,
% <https://doi.org/10.1007/s11263-011-0474-7 Energy-based geometric
% multi-model fitting>, _International Journal of Computer Vision_ 97
% (2012), 123-147, gives the PEARL scheme by which
% |calcParentFromEnergy| minimises the energy.

%% Next
%
% <MaParentGrainReconstruction2.html Reconstruction with Twins> applies the
% same energy to martensite, where a second step separates every austenite
% grain into its host and twin domains.
% <TiBetaReconstruction.html Parent Beta Reconstruction> reconstructs this
% map through the variant graph instead.
