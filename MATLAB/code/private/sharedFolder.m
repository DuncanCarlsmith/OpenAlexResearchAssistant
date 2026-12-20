function folder = sharedFolder()
%SHAREDFOLDER  Return the location of the folder shared by MATLAB and Python.
%
% Inputs: none.
% Outputs: folder (char), the full path of the shared folder of the package.
% Equations: none.

    % Find the project folder from the location of this file.
    here = fileparts(mfilename('fullpath'));
    projectFolder = fileparts(fileparts(fileparts(here)));
    folder = fullfile(projectFolder, 'shared');
end
