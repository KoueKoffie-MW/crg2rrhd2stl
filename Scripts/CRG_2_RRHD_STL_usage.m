% Note requires the OpenCRG API to be installed (On the path)

crgFile = 'demo7';    % crgFile: string, the name of the CRG file (without extension)
outputOptions = [1,2,3,4,5];  % outputOptions: array, specify outputs [1: Fig, 2: STL, 3: RRHD, 4: GeoTIFF, 5: Simscape Grid]
originalResolution = 1;     % originalResolution: boolean, set to true to use original resolution
longitudinalPoints = 2500;  % longitudinalPoints: integer, number of longitudinal points (if not using original resolution)
lateralPoints = 100;         % lateralPoints: integer, number of lateral points (if not using original resolution)
gridResolution = 0.5;       % gridResolution: float, optional, spatial resolution in meters for GeoTIFF and Simscape Grid

tic
CRG_2_RRHD_STL(crgFile, outputOptions, originalResolution, longitudinalPoints, lateralPoints, gridResolution)
toc