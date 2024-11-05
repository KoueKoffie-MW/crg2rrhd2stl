% Note requires the OpenCRG API to be installed (On the path)

crgFile = 'CRG_Kyalami';    % crgFile: string, the name of the CRG file (without extension)
outputOptions = [1,2,3];  % outputOptions: array, specify which outputs to generate [1, 2, 3] for MATLAB Figure, STL, RRHD
originalResolution = 1;     % originalResolution: boolean, set to true to use original resolution
longitudinalPoints = 5000;  % longitudinalPoints: integer, number of longitudinal points (if not using original resolution)
lateralPoints = 50;         % lateralPoints: integer, number of lateral points (if not using original resolution)


tic
CRG_2_RRHD_STL(crgFile, outputOptions, originalResolution, longitudinalPoints, lateralPoints)
toc