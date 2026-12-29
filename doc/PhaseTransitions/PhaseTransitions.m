%% Phase Transitions
%
% During a solid-state phase transition, new crystals do not appear at random
% orientations.
% The old lattice remains while the new one forms, so a low-energy change keeps
% as many atomic planes and directions aligned as possible.
% The result is a fixed angular relation between parent and child lattices,
% the *orientation relationship* (OR).
% The same OR applies wherever that transformation occurs.
%
% Symmetry turns that one relation into several possible child orientations.
% A parent lattice with 24 proper rotations can satisfy the same relation in
% distinct ways.
% These possibilities are the *variants*, and one parent grain commonly
% transforms into several variants at once.
% <ParentChildVariants.html Parent and Child Variants> introduces both terms
% step by step.

plottingConvention.default('y↑→x');

%% See the variants from one parent
%
% The example uses a Kurdjumov-Sachs (KS) relationship between parent
% austenite and child ferrite.
% The pole figure shows the child orientations that one parent orientation can
% produce.

csParent = crystalSymmetry('m-3m',[3.65 3.65 3.65],...
  'mineral','Austenite');
csChild = crystalSymmetry('m-3m',[2.87 2.87 2.87],...
  'mineral','Ferrite');

p2c = orientation.KurdjumovSachs(csParent,csChild);

oriParent = orientation.byEuler(0,0,0,csParent);
oriChild = variants(p2c,oriParent);

plotPDF(oriChild,Miller(0,0,1,csChild),...
  'MarkerSize',8,'figSize','small')

%%
% Notice the 24 variants produced from one parent orientation.
% Each contributes three symmetrically equivalent (001) poles, so the figure
% carries 72 pole positions.
% KS gives 24 variants, whereas the Nishiyama-Wassermann relationship gives 12.
% A real steel may follow neither ideal relationship exactly.
% The measured data must determine which relationship and variants are present.

%% Read the transformation backwards
%
% In many experiments only the child phase survives to be measured.
% Examples include martensite, ferrite, and alpha titanium.
% The former parent-grain structure may nevertheless control the material's
% properties, so the metallurgist wants to recover it.
%
% Parent grain reconstruction solves this inverse problem.
% Children from one parent are variants of a common parent orientation.
% Neighbouring child grains that are mutually consistent with the OR can
% therefore be traced back to one parent.
%
% The reconstruction has two steps that must remain distinct.
% First, each child grain is transformed individually to a candidate parent
% orientation.
% Second, neighbouring candidates with compatible parent orientations are
% merged into one parent-grain footprint.
%
% <<parent-reconstruction-workflow.svg>>
%
% The middle panel keeps the child-grain footprints separate while their
% candidate parent orientations align.
% Only the final merge removes the internal boundaries and creates the
% reconstructed parent grain.
%
% A single child grain is compatible with several possible parents.
% Choosing among them requires evidence from neighbouring grains.
% Reconstruction methods are therefore graph problems rather than independent
% calculations for each grain.

%% Relate variants, packets, and Bain groups
%
% A *packet* is a coarse grouping of variants that share the same habit plane.
% For KS-type martensite, this is the parent {111} plane to which a variant's
% child lattice aligns.
%
% A *Bain group* is a coarse grouping by Bain correspondence.
% It records which parent {001} cube-axis plane a variant's child lattice
% aligns to.
%
% Packet and Bain group are independent classifications of the same variants.
% A variant belongs to one packet and one Bain group, but neither grouping is a
% subdivision of the other.

%% The recommended workflow
%
% A reconstruction takes a map with its child grains and a first guess of
% the OR.
% For martensite in steel it reads
%
%   job = parentGrainReconstructor(ebsd,grains);
%   job.p2c = orientation.KurdjumovSachs(job.csParent,job.csChild);
%   job.calcParent2Child
%   job.calcParentFromNeighborEnergy('twin',CSL(3,job.csParent))
%   job.calcTwinPixels
%   job.mergeSimilar('threshold',2.5*degree,'minPixel',25)
%   parentGrains = job.parentGrains;
%
% The third line fits the OR to the map.
% The next two are the transformation: they choose the parent orientations
% and separate annealing twins.
% |mergeSimilar| is the merge.
%
% <MaParentGrainReconstruction.html Parent Austenite Reconstruction>
% explains every line on a martensite map and is the page to start with.
% <TiBetaReconstruction.html Parent Beta Reconstruction> applies the
% workflow to titanium, where the step for the twins is left out.
% <OrientationRelationshipFit.html Fitting the Orientation Relationship>
% explains how the fit works and when to repeat it.

%% Choose a method
%
% The methods differ in how they choose the parent orientations.
%
% || *method* || *idea* || *when to use it* ||
% || <MaParentGrainReconstructionAdvanced.html neighbour energy> || neighbouring child grains agree on their parent orientation || first choice, also where the orientation changes within a parent grain ||
% || <MaParentGrainRegion.html region energy> || every parent grain has one orientation, its twins included || uniform parent grains, twin statistics, a probability for every child grain ||
% || <MaParentGrainVariant.html variant graph> || candidates of neighbouring child grains vote for each other || control over the single steps, choice of a parent orientation by hand ||
%
% The neighbour energy takes seconds on the maps of this chapter.
% The region energy takes much longer.

%% Before and after the reconstruction
%
% <MartensiteVariants.html Martensite Variants> assigns variants, packets
% and Bain groups in a map where the parent orientation is still known.
% It is the easiest place to see what an OR does.
%
% <TransformationTexture.html Transformation Texture> asks the forward
% question: given a parent texture and an OR, what child texture results?

%% Connect to the prerequisite chapters
%
% An OR is a <Misorientations.html misorientation> with the additional parent
% and child phase symmetries.
% Reconstructed grains use the segmentation model introduced in
% <Grains.html Grains>.
% Their measurements and maps come from <EBSDAnalysis.html EBSD Analysis>.

%% References
%
% * R. Hielscher, <https://arxiv.org/abs/2612.43864 Parent grain
% reconstruction by energy minimisation>, _arXiv_ (2026), introduces the
% neighbour energy and the region energy and compares them with the variant
% graph on 249 maps with a known reference.
% * F. Niessen, T. Nyyssönen, A. A. Gazder, and R. Hielscher,
% <https://doi.org/10.1107/S1600576721011560 Parent grain reconstruction from
% partially or fully transformed microstructures in MTEX>, _Journal of Applied
% Crystallography_ 55 (2022), 180-194, defines the generic MTEX reconstruction
% framework and its transform-and-merge workflow.
% * S. Morito, X. Huang, T. Furuhara, T. Maki, and N. Hansen,
% <https://doi.org/10.1016/j.actamat.2006.07.009 The morphology and
% crystallography of lath martensite in alloy steels>, _Acta Materialia_ 54
% (2006), 5323-5331, gives the variant and packet crystallography summarized
% here.

%% Next
%
% <ParentChildVariants.html Parent and Child Variants> computes the child
% variants of one parent and the candidate parents of one child.
% Readers who know these terms continue with <MartensiteVariants.html
% Martensite Variants>, or go straight to the reconstruction in
% <MaParentGrainReconstruction.html Parent Austenite Reconstruction>.
