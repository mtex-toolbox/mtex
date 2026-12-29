%% Parent Grain Reconstruction by Regions
%
% The *region energy* reconstructs the austenite grains of a martensite EBSD
% map together with their annealing twins.
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% chooses a parent orientation for every child grain from the agreement with
% its neighbours.
% The region energy instead looks for whole parent grains, and fits one
% orientation to each of them.
%
% An *annealing twin* of austenite is misoriented from its host by 60 degrees
% about the normal of a {111} plane, the twin plane.
% A host has four such twins, one for every {111} plane.
% A host together with its twins is a *family*.
% The reconstruction has three steps:
%
% # divide the child grains into families,
% # decide for every pixel whether it belongs to the host or to a twin,
% # merge the grains on the same host or twin.
%
% The first two steps minimise an energy, so they need no thresholds on
% votes or probabilities.
% They take much longer than the neighbour energy, and this page uses a
% section of the map.

plottingConvention.default('y↑→x');
mtexdata martensite

ebsd = ebsd(ebsd.pos.x > 190 & ebsd.pos.x < 300 & ebsd.pos.y > 130);

%% Set up the job and fit the OR
%
% The child grains are segmented and the orientation relationship (OR) is
% fitted as in <MaParentGrainReconstruction.html Martensite Parent Grain
% Reconstruction>.

[grains,ebsd] = calcGrains(ebsd,'angle',3*degree,...
  'minPixel',2,'alpha',12,'closeInnerBoundary');
grains = smoothBoundary(grains);

job = parentGrainReconstructor(ebsd,grains);
job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
job.calcParent2Child

plot(ebsd('Iron bcc'),'ipfz','figSize','large')
hold on
plot(grains.boundary)
hold off

%% Divide the child grains into families
%
% A child orientation may stem from 24 parent orientations through the OR.
% The *misfit* of a child grain to a family is the angle between the host or
% one of its twins and the nearest of these 24 orientations.
%
% <parentGrainReconstructor.calcParentFromRegionEnergy.html
% |calcParentFromRegionEnergy|> divides the child grains into connected
% families and gives each family a host orientation.
% It balances two costs.
% A child grain pays for its misfit, and a family for the length of its
% boundary.
% A small misfit costs nothing, and above a cap the cost stays constant, so
% a badly fitting grain cannot dominate the result.
% The option |'twin'| names the misorientation of the twin, here
% |CSL(3,job.csParent)|.

job.calcParentFromRegionEnergy('twin',CSL(3,job.csParent))

%%
% |job.familyId| holds the family of every grain, and |job.familyHost| the
% host orientation of every family.
% The map shows every child grain in the colour of its host.

isT = job.isTransformed;
plot(job.grains(isT),job.familyHost(job.familyId(isT)),...
  'figSize','large','micronbar','off')

%%
% Each area of one colour is a family.
% Twins do not show, since they belong to the family of their host.

%% Adjusting the energy to the map
%
% How closely child grains fit their parent differs from map to map.
% It depends on the deformation, on the indexing and on how well a single OR
% describes the map.
% The free misfit of 2 degrees and the cap of 7 degrees are therefore
% multiplied by a scale, which |calcParentFromRegionEnergy| measures on the
% map.

scale = job.familyScale

%%
% A value of 1 means that the child grains fit their parents as closely as
% expected.
% The scale grows for a map with a larger scatter and never falls below 1.
% The option |'scale'| sets it by hand.
%
% The option |'boundaryCost'| is the price of the boundary between two
% families, 8 by default.
% Parent grains that are only a few pixels wide need a smaller value,
% otherwise they are absorbed by their neighbours.

%% How certain the families are
%
% <parentGrainReconstructor.calcEnergyReliability.html
% |calcEnergyReliability|> estimates for every child grain the probability
% that it is in the right family.
% The estimate rests on how much the energy would rise if the child grain
% changed to another family, or if two neighbouring families were joined.

job.calcEnergyReliability

childGrains = job.grainsPrior(isT);
plot(childGrains,childGrains.familyProbability,'noBoundary',...
  'figSize','large')
mtexColorbar('title','probability of the family')

%%
% The probability is close to 1 inside the families.
% It drops along some of their boundaries and in the small families at the
% edge of the map, which only a few child grains support.
% It does not tell whether a child grain belongs to the host or to a twin.

uncertainArea = sum(childGrains(childGrains.familyProbability<0.9).area)...
  / sum(childGrains.area)

%%
% Child grains with a probability below 0.9 cover a few percent of the map.

%% Separate host and twins pixel by pixel
%
% A host and its twin share the twin plane, and the martensite that formed
% on this plane has almost the same orientation in both.
% The segmentation can therefore join martensite on both sides of a twin
% boundary into one child grain.
% <parentGrainReconstructor.calcTwinPixels.html |calcTwinPixels|> lets every
% pixel choose between the host and the twins of its family, and cuts the
% child grains whose pixels choose differently.
% A boundary between host and twin is cheap along the trace of the twin
% plane, the line in which this plane cuts the map.
%
% <MaParentGrainReconstructionAdvanced.html Options of the Neighbour
% Energy> shows the effect of this step and its options.

job.calcTwinPixels('alpha',12);

%% Merge the parent grains
%
% After the region energy <parentGrainReconstructor.mergeSimilar.html
% |mergeSimilar|> needs no threshold.
% It merges neighbouring grains of one family that are on the same host or
% on the same twin.
% The option |'minPixel'| removes parent grains of fewer than 25 pixels as
% noise, and the grains around them grow over their pixels.
%
% <grain2d.reduceBoundary.html |reduceBoundary|> and
% <grain2d.smoothBoundary.html |smoothBoundary|> smooth the outlines, which
% follow the single pixels.

job.mergeSimilar('minPixel',25,'alpha',12);
parentGrains = smoothBoundary(reduceBoundary(job.parentGrains,3));

%%
% <parentGrainReconstructor.calcParentGrainsPixel.html
% |calcParentGrainsPixel|> is another way from the pixels to the parent
% grains.
% It segments the parent orientations of the pixels with
% <EBSD.calcGrains.html |calcGrains|> and leaves out every pixel that misses
% the OR by more than |'maxFit'|.
% It is called instead of |mergeSimilar|:
%
%   parentGrains = job.calcParentGrainsPixel('maxFit',3.5*degree)

%%
% A boundary between two parent grains of one family is a twin boundary.
% It is drawn in white.

familyId = job.familyId(job.isParent);
gB = parentGrains.boundary('Iron fcc','Iron fcc');
gBFamily = familyId(parentGrains.id2ind(gB.grainId));
isTwinBoundary = gBFamily(:,1) == gBFamily(:,2);

plot(parentGrains,'ipfz','figSize','large','micronbar','off')
hold on
plot(parentGrains.boundary,'lineWidth',3)
plot(gB(isTwinBoundary),'lineWidth',2,'lineColor','w')
hold off

%%
% The twin boundaries are nearly straight, and the opposite sides of a
% lamella run parallel.
% The short lamella inside the dark blue grain ends too early.
% The pixels above its tip fit the twin slightly better than the host, but
% the gain is smaller than the price of two long boundaries.
% <MaParentGrainReconstruction.html Martensite Parent Grain Reconstruction>
% finds this lamella in its full length.

%% Phases without twins
%
% Without the option |'twin'| a family holds no twins, so every family is one
% parent grain.
% The parent grains then follow from two calls:
%
%   job.calcParentFromRegionEnergy
%   job.mergeSimilar
%
% This suits phases like the beta titanium of <TiBetaReconstruction.html
% Parent Beta Reconstruction>.

%% Twins and hosts
%
% |parentGrains.twinId| is 0 for a host and 1 to 4 for its twins.
% Larger values belong to twins of a twin.
% The map shows the hosts in grey.

isTwin = parentGrains.twinId > 0;

plot(parentGrains(~isTwin),'faceColor',[0.85 0.85 0.85],...
  'figSize','large','micronbar','off')
hold on
plot(parentGrains(isTwin),'ipfz')
plot(parentGrains.boundary,'lineWidth',3)
hold off

%%
% The host is the part of a family with the largest area.
% Where the edge of the map cuts a family, host and twin may therefore be
% swapped.
%
% The labels give the usual twin statistics directly: the share of the area
% that belongs to twins, and the share of the boundary length that belongs
% to twin boundaries.

twinFraction = sum(parentGrains(isTwin).area) / sum(parentGrains.area)

twinBoundaryFraction = sum(gB(isTwinBoundary).segLength) / ...
  sum(gB.segLength)

%%
% The misorientations between the parent grains confirm the labels.
% Here every twin boundary lies within 2 degrees of |CSL(3)|, and no
% boundary between two families does.

ori = parentGrains('id',gB.grainId).meanOrientation;
isSigma3 = angle(inv(ori(:,1)) .* ori(:,2),CSL(3,job.csParent)) < 2*degree;

len = gB.segLength;
sigma3InsideFamilies = ...
  sum(len(isSigma3 & isTwinBoundary)) / sum(len(isTwinBoundary))
sigma3BetweenFamilies = ...
  sum(len(isSigma3 & ~isTwinBoundary)) / sum(len(~isTwinBoundary))

%% The scatter within the parent grains
%
% <parentGrainReconstructor.calcParentEBSD.html |calcParentEBSD|> gives every
% pixel the mean orientation of its parent grain.
% With the flag |'exactOR'| it takes the parent orientation that the child
% orientation of the pixel predicts through the OR.
% Of the 24 possible ones this is the one nearest to its parent grain.
% The map shows how far it lies from the mean orientation.

parentEBSD = job.calcParentEBSD('exactOR');
parentEBSD = parentEBSD('Iron fcc');

inGrain = parentEBSD.grainId > 0;
omega = nan(size(parentEBSD));
omega(inGrain) = angle(parentEBSD(inGrain).orientations,...
  job.parentGrains('id',parentEBSD(inGrain).grainId).meanOrientation);

plot(parentEBSD,omega./degree,'figSize','large')
setColorRange([0 5])
mtexColorMap LaboTeX
mtexColorbar('title','misorientation to the parent grain (degrees)')
hold on
plot(parentGrains.boundary,'lineWidth',2)
hold off

%%
% Most pixels lie one or two degrees from their parent grain.
% The larger deviations form streaks along the laths, so they belong to the
% single child grains.
% The straight white line in the lower half is most likely a scratch, whose
% pixels have no orientation.

%% References
%
% * R. Hielscher, <https://arxiv.org/abs/2612.43864 Parent grain
% reconstruction by energy minimisation>, _arXiv_ (2026), introduces the
% region energy and the pixel step used here and compares them with the
% neighbour energy and the variant graph on 249 maps with a known
% reference.
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction
% from partially or fully transformed microstructures in MTEX>, _Journal
% of Applied Crystallography_ 55 (2022), 180-194, defines the generic MTEX
% reconstruction framework and the |parentGrainReconstructor| class.
% * T. Nyyssönen, M. Isakov, P. Peura, and V.-T. Kuokkala,
% <https://doi.org/10.1007/s11661-016-3462-2 Iterative determination of the
% orientation relationship between austenite and martensite from a large
% amount of grain pair misorientations>, _Metallurgical and Materials
% Transactions A_ 47 (2016), 2587-2590, gives the OR-fitting method.
% * H. Isack and Y. Boykov,
% <https://doi.org/10.1007/s11263-011-0474-7 Energy-based geometric
% multi-model fitting>, _International Journal of Computer Vision_ 97
% (2012), 123-147, gives the PEARL scheme by which
% |calcParentFromRegionEnergy| minimises the energy of step 1.
% * Y. Boykov, O. Veksler, and R. Zabih,
% <https://doi.org/10.1109/34.969114 Fast approximate energy minimization
% via graph cuts>, _IEEE Transactions on Pattern Analysis and Machine
% Intelligence_ 23 (2001), 1222-1239, gives the expansion moves that
% minimise the energies of step 2.

%% Next
%
% <MaParentGrainVariant.html Parent Grain Reconstruction by the Variant
% Graph> reconstructs the same map by clustering the candidates of the
% child grains.
