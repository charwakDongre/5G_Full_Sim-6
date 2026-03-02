function [precoded_signal, beamforming_gain] = beamforming(cfg, tx_signal, ...
                                                aod_deg, actual_aod_deg)
% beamforming.m
% Digital beamforming with realistic angle-dependent gain.
%
% Key fix: beam is steered toward estimated AoD, but the actual UE angle
% has random error (imperfect CSI). The gain falls off as the beam misses.
% This produces per-user, per-TTI variation in effective beamforming gain.
%
% Inputs:
%   cfg            - system config
%   tx_signal      - [N x 1] baseband signal
%   aod_deg        - beam steering angle (estimated, degrees)
%   actual_aod_deg - true UE angle (may differ due to CSI error)
%
% Outputs:
%   precoded_signal  - [N x num_TX] beamformed signal
%   beamforming_gain - scalar effective gain (varies per user/TTI)

N_tx = cfg.num_TX_antennas;
N_rx = cfg.num_RX_antennas;

%% Beam steering vector (toward estimated angle)
steer_rad   = aod_deg * pi / 180;
antenna_idx = (0:N_tx-1)';
w_beam      = exp(1j * pi * antenna_idx * sin(steer_rad)) / sqrt(N_tx);

%% Actual channel array response (true UE angle)
actual_rad  = actual_aod_deg * pi / 180;
a_actual    = exp(1j * pi * antenna_idx * sin(actual_rad));

%% Array gain = |w^H * a|^2  (dot product of beam with actual response)
% Perfect alignment -> gain = N_tx
% Misalignment      -> gain drops following sinc-like pattern
array_gain_TX = abs(w_beam' * a_actual)^2;   % [0 .. N_tx]

%% Receive MRC gain (N_rx antennas combining)
array_gain_RX = N_rx;

%% Total beamforming gain
beamforming_gain = array_gain_TX * array_gain_RX;

%% Precoded signal
precoded_signal = tx_signal * w_beam.';

end
