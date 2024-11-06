function CRG_2_RRHD_STL(crgFile, outputOptions, originalResolution, longitudinalPoints, lateralPoints)
    % Generate road data and outputs based on settings
    %
    % crgFile: string, the name of the CRG file (without extension)
    % outputOptions: array, specify which outputs to generate [1, 2, 3] for MATLAB Figure, STL, RRHD
    % originalResolution: boolean, set to true to use original resolution
    % longitudinalPoints: integer, number of longitudinal points (if not using original resolution)
    % lateralPoints: integer, number of lateral points (if not using original resolution)

    % Load CRG data
    crgData = crg_read([crgFile '.crg']);

    % Determine size of data in CRG File
    [Np_l, Np_w] = size(crgData.z);

    if originalResolution
        % Use original resolution
        u = linspace(crgData.head.ubeg, crgData.head.uend, Np_l);
        v = linspace(crgData.head.vmin, crgData.head.vmax, Np_w);
        centerIndex = floor(Np_w / 2);
        disp(['Longitudinal Points = ', num2str(Np_l)])
        disp(['Lateral Points = ', num2str(Np_w)])
    else
        % Use custom resolution
        u = linspace(crgData.head.ubeg, crgData.head.uend, longitudinalPoints);
        v = linspace(crgData.head.vmin, crgData.head.vmax, lateralPoints);
        centerIndex = floor(lateralPoints / 2);
        disp(['Original Longitudinal Points = ', num2str(Np_l),' Number used = ', num2str(longitudinalPoints)])
        disp(['Original Lateral Points = ', num2str(Np_w),' Number used = ', num2str(lateralPoints)])
    end

    % Create a grid of (u, v) pairs
    [U, V] = meshgrid(u, v);
    puv = [U(:), V(:)]; % Flatten the grid into a list of (u, v) pairs

    % Evaluate Cartesian coordinates
    [pxy, crgData] = crg_eval_uv2xy(crgData, puv);

    % Evaluate Z-height (elevation) for the same (u, v) pairs
    z_height = crg_eval_uv2z(crgData, puv);
    
    % % Evaluate slopes
    % pp = 0;
     % Slope = crg_ext_slope(crgData);
     % Banking = crg_ext_banking(crgData);

    % Reshape the output for visualization
    X = reshape(pxy(:, 1), size(U));
    Y = reshape(pxy(:, 2), size(V));
    Z = reshape(z_height, size(U)); % Ensure Z matches the size of X and Y
    % SlopeLateral = reshape(slope(:, 2), size(U)); % Lateral slope (cross-slope)

% Calculate banking angles from lateral slopes
% Assuming slope is given in radians, convert to degrees if needed
% bankingAngles = atan(SlopeLateral); % Convert slope to angle

% If slope is in radians and you need degrees, use:
% bankingAngles = rad2deg(bankingAngles);

% Use bankingAngles in your simulation setup
% For example, use it in the UnrealRoad API or other simulation environments

    % Generate MATLAB Figure
    if ismember(1, outputOptions)
        figure;
        surf(X, Y, Z, 'EdgeColor', 'none');
        title('Road Surface as a 3D Surface');
        xlabel('X Coordinate');
        ylabel('Y Coordinate');
        zlabel('Elevation');
        axis equal;
        colormap('jet');
        colorbar;
    end

    % Generate STL file
    if ismember(2, outputOptions)
        faces = delaunay(U, V);
        vertices = [X(:), Y(:), Z(:)];
        stlwrite(triangulation(faces, vertices), [crgFile '.stl']);
    end

    % Generate RRHD file
    if ismember(3, outputOptions)
        rrMap = roadrunnerHDMap();

        rrMap.Lanes(1,1) = roadrunner.hdmap.Lane();
        rrMap.LaneBoundaries(2,1) = roadrunner.hdmap.LaneBoundary();

        [rrMap.Lanes.ID] = deal("Lane1");
        [rrMap.Lanes.TravelDirection] = deal("Forward");
        [rrMap.Lanes.LaneType] = deal("Driving");

        ctrBndry = [X(centerIndex,:); Y(centerIndex,:); Z(centerIndex,:)]';
        [rrMap.Lanes.Geometry] = deal(ctrBndry);

        rgtBndry = [X(1,:); Y(1,:); Z(1,:)]';
        lftBndry = [X(end,:); Y(end,:); Z(end,:)]';
        [rrMap.LaneBoundaries.ID] = deal("Left", "Right");
        [rrMap.LaneBoundaries.Geometry] = deal(lftBndry, rgtBndry);

        leftBoundary(rrMap.Lanes(1), "Left", Alignment="Forward");
        rightBoundary(rrMap.Lanes(1), "Right", Alignment="Forward");

        solidWhiteAsset = roadrunner.hdmap.RelativeAssetPath(AssetPath="Assets/Markings/SolidSingleWhite.rrlms");
        rrMap.LaneMarkings(1,1) = roadrunner.hdmap.LaneMarking();
        [rrMap.LaneMarkings.ID] = deal("SolidWhite");
        [rrMap.LaneMarkings.AssetPath] = deal(solidWhiteAsset);

        markingSpan = [0 1];
        markingRefSW = roadrunner.hdmap.MarkingReference(MarkingID=roadrunner.hdmap.Reference(ID="SolidWhite"));
        markingAttribSW = roadrunner.hdmap.ParametricAttribution(MarkingReference=markingRefSW, Span=markingSpan);
        [rrMap.LaneBoundaries.ParametricAttributes] = deal(markingAttribSW, markingAttribSW);

        filename = strcat(crgFile, '_RR.rrhd');
        write(rrMap, filename);
    end
end