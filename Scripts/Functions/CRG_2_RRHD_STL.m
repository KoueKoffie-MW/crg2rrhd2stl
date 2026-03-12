function CRG_2_RRHD_STL(crgFile, outputOptions, originalResolution, longitudinalPoints, lateralPoints, gridResolution)
    % Generate road data and outputs based on settings
    %
    % crgFile: string, the name of the CRG file (without extension)
    % outputOptions: array, specify which outputs to generate [1, 2, 3] for MATLAB Figure, STL, RRHD
    % originalResolution: boolean, set to true to use original resolution
    % longitudinalPoints: integer, number of longitudinal points (if not using original resolution)
    % lateralPoints: integer, number of lateral points (if not using original resolution)
    % gridResolution: float, optional, resolution in meters for GeoTIFF and Simscape Grid (default: 0.5)

    if nargin < 6 || isempty(gridResolution)
        gridResolution = 0.5;
    end

    % Load CRG data
    crgData = crg_read([crgFile '.crg']);

    % Determine size of data in CRG File
    [Np_l, Np_w] = size(crgData.z);

    % Extract base arrays
    u_orig = linspace(crgData.head.ubeg, crgData.head.uend, Np_l);
    if isfield(crgData.head, 'vinc') % constant v spacing
        v_orig = linspace(crgData.head.vmin, crgData.head.vmax, Np_w);
    else
        v_orig = crgData.v;
    end
    if isrow(u_orig); u_orig = u_orig'; end % make column
    if iscolumn(v_orig); v_orig = v_orig'; end % make row

    if originalResolution
        % Use original resolution
        u = u_orig';
        v = v_orig;
        centerIndex = floor(Np_w / 2);
        if centerIndex == 0; centerIndex = 1; end
        disp(['Longitudinal Points = ', num2str(Np_l)])
        disp(['Lateral Points = ', num2str(Np_w)])
    else
        % Use custom resolution
        u = linspace(crgData.head.ubeg, crgData.head.uend, longitudinalPoints);
        v = linspace(crgData.head.vmin, crgData.head.vmax, lateralPoints);
        centerIndex = floor(lateralPoints / 2);
        if centerIndex == 0; centerIndex = 1; end
        disp(['Original Longitudinal Points = ', num2str(Np_l),' Number used = ', num2str(longitudinalPoints)])
        disp(['Original Lateral Points = ', num2str(Np_w),' Number used = ', num2str(lateralPoints)])
    end

    % Create a grid of (u, v) pairs for output shape mapping
    [U, V] = meshgrid(u, v);

    % 1. Vectorized Cartesian Coordinates (X, Y)
    puv_center = [u(:), zeros(length(u), 1)];
    [pxy_center, crgData] = crg_eval_uv2xy(crgData, puv_center);
    
    puv_offset = [u(:), ones(length(u), 1)];
    [pxy_offset, crgData] = crg_eval_uv2xy(crgData, puv_offset);
    
    normals_x = pxy_offset(:, 1) - pxy_center(:, 1);
    normals_y = pxy_offset(:, 2) - pxy_center(:, 2);
    
    X = pxy_center(:, 1) + normals_x .* v(:)';
    Y = pxy_center(:, 2) + normals_y .* v(:)';
    X = X'; % Match [length(v), length(u)] meshgrid shape
    Y = Y'; 

    % 2. Vectorized Elevation (Z)
    Z_orig = double(crgData.z);
    
    if isfield(crgData, 'rz') && ~isempty(crgData.rz)
        rz = crgData.rz(:);
    else
        rz = crgData.head.zbeg + (u_orig - crgData.head.ubeg) * crgData.head.sbeg;
    end
    Z_orig = Z_orig + rz;
    
    if isfield(crgData, 'b') && length(crgData.b) > 1
        b_banking = crgData.b(:);
    else
        b_banking = crgData.head.bbeg * ones(Np_l, 1);
    end
    Z_orig = Z_orig + b_banking .* v_orig; 

    Z_orig = Z_orig'; % Transpose to match meshgrid shape: [Np_w, Np_l]
    
    if originalResolution
        Z = double(Z_orig);
    else
        [U_orig, V_orig] = meshgrid(double(u_orig), double(v_orig));
        Z = interp2(U_orig, V_orig, double(Z_orig), double(U), double(V), 'makima');
    end

    % Ensure X, Y, and Z are strictly double for all downstream functions
    X = double(X);
    Y = double(Y);
    Z = double(Z);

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
        faces = delaunay(double(U), double(V));
        vertices = double([X(:), Y(:), Z(:)]);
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

    % Generate GeoTIFF file
    if ismember(4, outputOptions)
        minX = min(X(:)); maxX = max(X(:));
        minY = min(Y(:)); maxY = max(Y(:));
        
        xq = minX:gridResolution:maxX;
        yq = minY:gridResolution:maxY;
        [Xq, Yq] = meshgrid(xq, yq);
        
        validIdx = ~isnan(X(:)) & ~isnan(Y(:)) & ~isnan(Z(:));
        F = scatteredInterpolant(X(validIdx), Y(validIdx), Z(validIdx), 'linear', 'nearest');
        Zq = F(Xq, Yq);
        
        R = maprefcells([minX, maxX], [minY, maxY], size(Zq));
        % Explicitly add a default Projected Coordinate System code (Web Mercator) so it doesn't fail
        geotiffwrite([crgFile '.tif'], Zq, R, 'CoordRefSysCode', 3857);
        disp(['GeoTIFF saved to ', crgFile, '.tif']);
    end

    % Generate Simscape Grid file
    if ismember(5, outputOptions)
        if ~exist('Zq', 'var')
            minX = min(X(:)); maxX = max(X(:));
            minY = min(Y(:)); maxY = max(Y(:));
            
            xq = minX:gridResolution:maxX;
            yq = minY:gridResolution:maxY;
            [Xq, Yq] = meshgrid(xq, yq);
            
            validIdx = ~isnan(X(:)) & ~isnan(Y(:)) & ~isnan(Z(:));
            F = scatteredInterpolant(X(validIdx), Y(validIdx), Z(validIdx), 'linear', 'nearest');
            Zq = F(Xq, Yq);
        end
        x = xq;
        y = yq;
        % Simscape expects Z matrix defined as Z(x,y) instead of Z(y,x) (meshgrid default)
        z = Zq';
        save([crgFile '_SimscapeGrid.mat'], 'x', 'y', 'z');
        disp(['Simscape Grid saved to ', crgFile, '_SimscapeGrid.mat']);
    end
end