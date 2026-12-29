% threads by OpenMP, on macOS by the runtime of MATLAB as the compiler has none

options = {'CFLAGS=$CFLAGS -fopenmp','LDFLAGS=$LDFLAGS -fopenmp'};
if strcmp(computer('arch'),'maca64')
  options = {'CFLAGS=$CFLAGS -Xclang -fopenmp',['-L' matlabroot '/bin/maca64'],'-lomp'};
elseif ismac
  options = {'CFLAGS=$CFLAGS -Xclang -fopenmp',['-L' matlabroot '/sys/os/maci64'],'-liomp5'};
end

mex(options{:},'-R2018a',cFile);
