function [cor,acq] = ctfCorrection(ebsd)
% the Euler to map alignment behind a .ctf file
%
% A .ctf refers its Euler angles to the sample primary frame CS0 while the
% map lies in the acquisition surface CS1. The tilt of that surface, AcqE2
% and AcqE3, is undone first, a rotation AcqE1 about its normal is not.
% Then CS1 is turned by 180 degree about y into the map, see
% EBSDReferenceFrame. Import applies it, export has to undo it again.
%
% Syntax
%   [cor,acq] = ctfCorrection(ebsd)
%
% Input
%  ebsd - @EBSD, the surface is taken from ebsd.opt.header
%
% Output
%  cor - @rotation
%  acq - acquisition surface AcqE1, AcqE2, AcqE3 in degree, zero if not stated

acq = [hdrGet(ebsd,{'AcqE1'},0), hdrGet(ebsd,{'AcqE2'},0), hdrGet(ebsd,{'AcqE3'},0)];

% the tilt is rotation.byEuler(0,AcqE2,AcqE3), zero angles leave the half turn exact
cor = rotation.byAxisAngle(yvector,pi) * ...
  rotation.byAxisAngle(zvector,-acq(3)*degree) * rotation.byAxisAngle(xvector,-acq(2)*degree);

end
