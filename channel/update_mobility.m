function [distances, positions, aod] = update_mobility(cfg, positions, user_types)
% update_mobility.m
% Updates UE positions each TTI based on random walk mobility model.
% H2H users move at pedestrian speed; M2M users are static.
%
% Inputs:
%   cfg        - system config
%   positions  - [num_users x 2] (x,y) positions in meters
%   user_types - [1 x num_users] 1=H2H, 2=M2M
%
% Outputs:
%   distances  - [1 x num_users] updated distances from gNB (m)
%   positions  - [num_users x 2] updated positions
%   aod        - [1 x num_users] angle of departure (degrees)

num_users = size(positions, 1);

for u = 1:num_users
    if user_types(u) == 1
        speed = cfg.UE_speed_H2H_ms * cfg.TTI_duration;   % meters per TTI
    else
        speed = 0;
    end

    if speed > 0
        % Random direction (uniform 0..2pi)
        theta         = 2*pi*rand();
        dx            = speed * cos(theta);
        dy            = speed * sin(theta);
        positions(u,:)= positions(u,:) + [dx, dy];

        % Reflect off cell boundary (keep UE inside cell)
        dist_from_BS = norm(positions(u,:));
        if dist_from_BS > cfg.cell_radius_m
            positions(u,:) = positions(u,:) * cfg.cell_radius_m / dist_from_BS;
        end
        % Minimum distance from gNB
        if dist_from_BS < 10
            positions(u,:) = positions(u,:) * 10 / max(dist_from_BS, 0.1);
        end
    end
end

% Recalculate distances and angles
distances = sqrt(sum(positions.^2, 2))';
aod       = atan2d(positions(:,2), positions(:,1))';

end
