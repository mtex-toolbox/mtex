%% Reference Frame Alignment
%
%%
% An EBSD map records where each measurement was taken and how the crystal
% there is oriented. Positions and orientations are meaningful together
% only when they are expressed in the same *specimen frame*.
%
% A *reference frame* is the coordinate system in which data are expressed.
% It has an identity, a basis and a default convention for drawing it. A
% specimen frame describes the sample, whereas a *crystal frame* is fixed to
% a phase's lattice. Point-group symmetry is attached to a frame but is not
% the frame itself. See <CrystalReferenceSystem.html Crystal Reference Frame>
% for that distinction.
%
% An <OrientationDefinition.html orientation> maps a crystal frame into a
% specimen frame. In an EBSD file its numerical representation is usually a
% triplet of Euler angles. The positions are $x$, $y$ coordinates in the map.
% If those two parts use different specimen frames, every result that
% combines them is wrong: a grain shape against its crystal, or a pole
% figure against the map. The numbers themselves do not reveal the error.
%
% MTEX therefore uses one invariant: *the Euler angles refer to the map
% frame*. The $x$ and $z$ axes of the map are exactly the axes about which
% the Bunge Euler rotations are defined. Data that arrives otherwise should
% be corrected during import.
%
% Read <EBSDImport.html Importing EBSD Data> first if |EBSD.load| is new to
% you. This page explains the frame decision that import cannot make for
% you. <AxesAlignment.html On Screen Coordinate System Alignment> treats
% plotting conventions in more detail.
%
%% The two specimen frames in a data file
%
% A vendor file may use one specimen frame for map positions and another
% for Euler angles. The EDAX export dialog shows the mismatch plainly.
%
% <<edax_coordinate_systems.png>>
%
% The blue axes $x$ and $y$ describe the map coordinates. The red axes
% $A_1$, $A_2$, $A_3$ describe the frame used by the Euler angles and hence
% by every pole figure computed from them. None of the four settings makes
% those axes coincide. Oxford and Bruker files present the same problem
% with different alignments.
%
% Establish the physical specimen frame before choosing a setting. An
% asymmetric mark on the sample can link its directions to the SEM image,
% while a crystal of known orientation checks the link from the diffraction
% pattern to the lattice. Repeat this calibration when the microscope,
% detector or acquisition convention changes. Do not choose a correction
% merely because its map resembles the vendor display.
%
% EDAX numbers the alignments 1 to 4. Setting 2 is by far the most common,
% but an |.ang| file does not store the setting. MTEX therefore assumes
% setting 2 and reports that assumption when none is supplied. State the
% setting explicitly when it is known, or pass |'setting',0| when the two
% frames already coincide and no correction is required. For the |.ang| files
% of NanoMegas ASTAR, which <EBSD.load.html |EBSD.load|> recognises by their
% first line, the assumed setting is 4.

specimenFrame.specimen.makeDefault;
plottingConvention.default('y↓→x');

ebsd = EBSD.load([mtexEBSDPath filesep 'olivineopticalmap.ang'],'setting',2);

EulerCorrection = ebsd.EulerCorrection

%%
% The displayed rotation is the import's audit record: it is the correction
% selected by setting 2. Keeping the object itself silent avoids printing
% phase and property details that do not answer the frame question.
%
% A format without a numbered catalogue takes the correction directly.
% |EulerCorrection| is the rotation that maps the Euler-angle frame onto
% the map frame:
%
%   ebsd = EBSD.load(fileName,'EulerCorrection',rotation.map(xvector,xvector,zvector,-zvector))
%
% This correction changes the imported orientations so that position and
% orientation agree. It is not a plotting command. The small indicator in
% the corner of the following map is switched on by |'refFrame','on'|. It
% states the current screen layout: $x$ points east, $y$ south and $z$ into
% the screen.

plot(ebsd('olivine'),'ipfz','refFrame','on')

%% Screen layout is a different question
%
% A map need not appear on screen as it did in the commercial software.
% Whether the picture is upside down is a choice of display. Whether the
% map and orientations are aligned with the specimen is a question of
% correctness, and only the latter can invalidate the analysis.
%
% A *plotting convention* states how a reference frame is laid out on
% screen. It never changes the data. Passing |'how2plot'| to one plot
% changes that plot alone.

% draw x down and y east for this plot only
plot(ebsd('olivine'),'ipfz','how2plot','x↓→y','refFrame','on')

%%
% The two screen directions are unchanged, but the axes drawn along them
% have swapped: $x$ now runs down and $y$ to the right. The picture is
% therefore reflected about the diagonal from top left to bottom right. The
% large red grain that was at the right edge is now at the bottom left, and
% the corner indicator has flipped from $z$ into the screen to $z$ out of
% it. Every grain kept its colour, because neither coordinates nor
% orientations changed.
%
% To change the convention
% for a whole session, use |plottingConvention.default| as at the top of
% this page.
%
% Imported data initially uses the generic specimen frame with axes $X$,
% $Y$, $Z$. Once their physical meaning is known, the frame can instead be
% named as a rolling frame with RD, TD, ND, or as a geological frame. See
% <AxesAlignment.html Named Reference Frames> for that step.
%
%% Check the alignment against the specimen
%
% No value stored in the map can prove that its absolute frame is correct.
% The check must use independent knowledge of the material or specimen.
% The most direct test for this olivine map is to draw each large grain's
% crystal shape at the measured orientation and compare crystal habit with
% grain shape.

% reconstruct grains
grains = calcGrains(ebsd);

% use the crystal shape for olivine
cS = crystalShape.olivine;

% select large grains and show the count used below
largeGrains = grains(grains.numPixel>500);
numLargeGrains = length(largeGrains)

% draw the measured orientations and overlay the crystal shapes
plot(ebsd('olivine'),'ipfz','refFrame','on','Location','se')
hold on
plot(largeGrains,cS,'colored')
hold off
legend off

%%
% Eight grains pass the size threshold. Most are nearly equant and say
% little, but the elongated grain at the right edge carries an elongated
% crystal pointing the same way. That agreement is expected for this rock.
% It is useful evidence only because the olivine habit is known
% independently; equant grains or a material without shape-preferred
% orientation would not provide the same check. A wrong frame would turn
% or mirror the crystals systematically against the grains.
%
% A second check compares a pole figure with a known specimen direction or
% feature such as foliation, lineation, RD, TD or ND.

h = Miller({1,0,0},{0,1,0},{0,0,1},ebsd('O').CS);
plotPDF(ebsd('O').orientations,h,'contourf')

%%
% Pole figures describe directions in the specimen, so MTEX draws them in
% the same frame as the map: $x$ east and $y$ south here. A direction read
% from the map is therefore the same direction in the pole figure. The
% three plots contain sharp maxima rather than an even covering, so the
% specimen is textured. The strongest (010) maximum lies on the eastern
% rim, along the map's $x$ axis.
%
% Texture alone does not certify the frame. This maximum becomes a check
% only when an independent observation says that the corresponding crystal
% direction should align with that specimen direction.
%
%% Change the map coordinates alone
%
% The following three operations are diagnostic demonstrations after a
% consistent import. They show why an incorrect result can still look
% ordinary. Rotating only the map coordinates flips or turns the picture
% while leaving the orientations unchanged. This is useful when the map was
% recorded mirrored with respect to the specimen.

rot = rotation.byAxisAngle(yvector,180*degree);
ebsd_rot = rotate(ebsd,rot,'keepEuler');

% reconstruct grains
grains = calcGrains(ebsd_rot);

% select only large grains
largeGrains = grains(grains.numPixel>500);

% put the reference-frame indicator where no crystal covers it
plot(ebsd_rot('olivine'),'ipfz','refFrame','on','Location','ne')

% overlay the crystal shapes
hold on
plot(largeGrains,cS,'colored')
legend off
hold off

%%
% The map is mirrored left to right. The large red grain has moved from the
% right edge to the left, while each crystal is drawn as before at the
% mirrored position of its grain. The two frames have been pulled apart on
% purpose, yet the result still looks like an ordinary map. That is what a
% wrongly imported data set looks like, and why the correction belongs at
% import.
%
%% Change the Euler angles alone
%
% The opposite operation keeps the coordinates and turns only the
% orientations.

ebsd_rot = rotate(ebsd,rot,'keepXY');

% reconstruct grains
grains = calcGrains(ebsd_rot);

% select only large grains
largeGrains = grains(grains.numPixel>500);

plot(ebsd_rot('olivine'),'ipfz','refFrame','on','Location','se')

% overlay the crystal shapes
hold on
plot(largeGrains,cS,'colored')
legend off
hold off

%%
% The grains remain where they were, while the crystals turn. The colours
% do not change: the key asks which crystal direction points along $z$,
% this rotation sends that direction to its opposite, and olivine has an
% inversion centre. Colour alone therefore cannot reveal this frame error.
% Only a quantity with directional shape can do so.
%
%% Rotate coordinates and orientations together
%
% Rotating both parts keeps the data self-consistent and moves the map as a
% whole. This active rotation is appropriate when the specimen really is to
% be reoriented by a known amount, for example to correct different mounting
% angles before several maps are compared. Translation is handled by
% <EBSD.shift.html |shift|> and rotation by <EBSD.rotate.html |rotate|>.
%
% This is distinct from a *frame change*, which re-expresses the same
% physical object in another reference frame without moving it. Naming an
% already calibrated frame and actively rotating data are not substitutes
% for one another.

% define a five degree rotation about z
rot = rotation.byAxisAngle(zvector,5*degree);

% rotate positions and orientations together
ebsd_rot = rotate(ebsd,rot);

% reconstruct grains
grains = calcGrains(ebsd_rot);

% select only large grains
largeGrains = grains(grains.numPixel>500);

plot(ebsd_rot('olivine'),'ipfz','refFrame','on','Location','se')

% overlay the crystal shapes
hold on
plot(largeGrains,cS,'colored')
legend off
hold off

%%
% The whole map is tilted by five degrees and the crystals move with it, so
% they still fit their grains.
%
%% The acquisition surface of an Oxford file
%
% Oxford files state the orientation of the surface the map was acquired
% on by three Euler angles in degree, as |AcqE1|, |AcqE2|, |AcqE3| in a
% |.ctf| file and as the section |[Acquisition Surface]| in a |.cpr| file.
% They rotate the sample surface frame CS1, in which the map lies, into the
% sample primary frame CS0, which the operator defines, e.g. as RD, TD, ND of
% a rolled sheet.
%
% A |.crc| file states the Euler angles of the crystals in CS1, a |.ctf|
% file states them in CS0. MTEX therefore undoes the tilt of the surface,
% |AcqE2| and |AcqE3|, when it reads a |.ctf| file, and then applies the
% rotation by 180 degree about y that aligns CS1 with the map. With that, both
% exports of one map give the same orientations. A |.ctf| file without a
% tilt needs only the second step, as does every |.cpr| file.
%
% A rotation |AcqE1| about the surface normal is not undone. This rule rests
% on two maps that AZtec exported in both formats. For the surface (0, -90, 0)
% the angles in the |.ctf| file are those in the |.crc| file turned by -90
% degree about x. For the surface (-90, 0, 0) both files hold the same
% angles. In <https://doi.org/10.5281/zenodo.14532401 another pair> with this
% surface the |.ctf| angles are reported to be turned by it, and no pair with
% both a tilt and a rotation about the normal was available, so verify the
% alignment of a map with |AcqE1| other than zero.
%
% MTEX reports a surface other than (0, 0, 0) during import and keeps it in
% |ebsd.opt.header|. An alignment stated explicitly takes precedence, e.g. to
% read a |.ctf| file without undoing the tilt:
%
%   ebsd = EBSD.load('map.ctf','EulerCorrection',rotation.byAxisAngle(yvector,180*degree))
%
%% Further reading
%
% * T.B. Britton et al., <https://doi.org/10.1016/j.matchar.2016.04.008
% Tutorial: crystal orientations and EBSD - or which way is up?>, Materials
% Characterization 117 (2016), 113-126. The paper gives practical tests for
% linking the specimen, map, diffraction-pattern and crystal frames.
% * <https://www.iso.org/standard/82749.html ISO 24173:2024>, Microbeam
% analysis - Guidelines for orientation measurement using electron
% backscatter diffraction, covers instrument calibration and reproducible
% orientation measurement.
% * The <https://github.com/oinanoanalysis/h5oina/blob/master/H5OINAFile.md#definition-of-coordinate-systems
% Oxford Instruments H5OINA specification> defines its microscope, sample,
% crystal and detector frames and states which one each stored field uses.
% * G. Nolze, <https://doi.org/10.1002/crat.201400427 Euler angles and
% crystal symmetry>, Crystal Research and Technology 50 (2015), 188-201,
% explains why identical physical orientations can have different Euler
% triplets when frame and symmetry conventions differ.
