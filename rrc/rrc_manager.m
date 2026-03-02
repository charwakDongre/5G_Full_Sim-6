function [rrc, rrc_overhead_TTIs] = rrc_manager(cfg, rrc, user_idx, ...
                                     has_data, t)
% rrc_manager.m
% Manages RRC state machine per UE.
%
% States:
%   0 = RRC_IDLE       - no connection, must do full setup (5 TTI delay)
%   1 = RRC_INACTIVE   - context preserved, fast resume (2 TTI delay)
%   2 = RRC_CONNECTED  - active, no delay
%
% Transitions:
%   IDLE -> CONNECTED  : on data arrival (setup_delay TTIs wasted)
%   INACTIVE -> CONNECTED : on data arrival (resume_delay TTIs wasted)
%   CONNECTED -> INACTIVE : after inactivity_timer TTIs with no data
%   INACTIVE -> IDLE   : not modelled (simplification)
%
% rrc struct:
%   .state          [1 x users]  current RRC state
%   .inactivity_ctr [1 x users]  TTIs since last data
%   .setup_ctr      [1 x users]  remaining TTIs for connection setup
%   .state_log      {users}      state history for plotting

rrc_overhead_TTIs = 0;   % TTIs this user cannot transmit due to RRC

%% State machine
switch rrc.state(user_idx)

    case 0   % RRC_IDLE
        if has_data
            if rrc.setup_ctr(user_idx) == 0
                % Start setup
                rrc.setup_ctr(user_idx) = cfg.RRC_setup_delay;
            end
            rrc.setup_ctr(user_idx) = rrc.setup_ctr(user_idx) - 1;
            rrc_overhead_TTIs       = 1;   % wasted TTI during setup
            if rrc.setup_ctr(user_idx) <= 0
                rrc.state(user_idx)     = 2;   % -> CONNECTED
                rrc.setup_ctr(user_idx) = 0;
            end
        end

    case 1   % RRC_INACTIVE
        if has_data
            if rrc.setup_ctr(user_idx) == 0
                rrc.setup_ctr(user_idx) = cfg.RRC_resume_delay;
            end
            rrc.setup_ctr(user_idx) = rrc.setup_ctr(user_idx) - 1;
            rrc_overhead_TTIs       = 1;
            if rrc.setup_ctr(user_idx) <= 0
                rrc.state(user_idx)          = 2;
                rrc.inactivity_ctr(user_idx) = 0;
                rrc.setup_ctr(user_idx)      = 0;
            end
        end

    case 2   % RRC_CONNECTED
        if has_data
            rrc.inactivity_ctr(user_idx) = 0;
        else
            rrc.inactivity_ctr(user_idx) = rrc.inactivity_ctr(user_idx) + 1;
            if rrc.inactivity_ctr(user_idx) >= cfg.RRC_inactivity_timer
                rrc.state(user_idx)          = 1;   % -> INACTIVE
                rrc.inactivity_ctr(user_idx) = 0;
            end
        end
end

% Log state for plotting
rrc.state_log(user_idx, t) = rrc.state(user_idx);

end
