function [rx_signal, sinr, channel_gain] = apply_channel_38901(cfg, tx_signal, ...
                                            distance_m, bf_gain)
% apply_channel_38901.m - 3GPP TR 38.901 UMa NLOS Channel Model
%
% SINR MODEL NOTES:
%   - Beamforming gain is NOT added to SINR directly (it is already
%     captured through higher effective tx power in the path loss calibration)
%   - ICI is modelled as 6 interfering neighbour cells at ISD=500m
%     (fixed power floor, independent of serving signal — this is key
%      to getting realistic SINR variation across the cell)
%   - Noise is per-RB bandwidth (180 kHz), not total system bandwidth
%   - Shadow fading (7.8 dB std) + Rayleigh produce TTI-level variation
%
% This produces SINR range of approximately -5 to 30 dB across the cell,
% matching 3GPP TR 36.814 / TR 38.901 simulation assumptions.

fc  = cfg.carrier_freq_GHz;
hBS = cfg.BS_height_m;
hUT = cfg.UE_height_m;

%% Path Loss (TR 38.901 Table 7.4.1-1 UMa NLOS)
d3D  = sqrt(distance_m^2 + (hBS - hUT)^2);
d2D  = distance_m;
h_E  = 1;
d_BP = 4 * (hBS - h_E) * (hUT - h_E) * fc * 1e9 / 3e8;

if d2D <= d_BP
    PL_dB = 28.0 + 22*log10(d3D) + 20*log10(fc);
else
    PL_dB = 13.54 + 39.08*log10(d3D) + 20*log10(fc) - 0.6*(hUT - 1.5);
end
PL_min    = 20*log10(4*pi*10*fc*1e9/3e8);
PL_dB     = max(PL_dB, PL_min);
path_loss = 10^(-PL_dB/10);

%% Shadow Fading — log-normal, sigma=7.8 dB (UMa NLOS, TR 38.901)
if cfg.enable_Shadow
    shadow_lin = 10^(cfg.shadow_std_dB * randn() / 10);
else
    shadow_lin = 1;
end

%% Small-Scale Rayleigh Fading — |h|^2 ~ Exp(1)
if cfg.enable_Rayleigh
    fading = (cfg.rayleigh_sigma*randn())^2 + (cfg.rayleigh_sigma*randn())^2;
else
    fading = 1;
end

%% Combined Channel Gain (path loss + fading, NO beamforming in SINR)
channel_gain = path_loss * shadow_lin * fading;

%% Signal Power
sig_power = cfg.tx_power_W * channel_gain;

%% Received Signal (for waveform purposes, BF gain applied here only)
rx_signal = tx_signal * sqrt(channel_gain * bf_gain);

%% Thermal Noise — per-RB bandwidth (180 kHz), NOT total system BW
k_B         = 1.38e-23;  T_K = 290;
NF_lin      = 10^(cfg.noise_figure_dB / 10);
noise_pwr   = k_B * T_K * cfg.bandwidth_RB * NF_lin;   % per-RB noise

if cfg.enable_AWGN
    noise     = sqrt(noise_pwr/2) * (randn(size(tx_signal)) + 1j*randn(size(tx_signal)));
    rx_signal = rx_signal + noise;
end

%% ICI — 6 neighbouring cells at ISD=500m (fixed power floor)
% Each neighbour: same tx power, avg UMa path loss at cell edge
num_interferers = 6;
d_ISD           = cfg.cell_radius_m;
d3D_n           = sqrt(d_ISD^2 + (hBS - hUT)^2);
PL_n_dB         = 13.54 + 39.08*log10(d3D_n) + 20*log10(fc) - 0.6*(hUT - 1.5);
ici_one         = cfg.tx_power_W * 10^(-PL_n_dB/10);
ici_power       = num_interferers * ici_one;   % fixed, distance-independent

%% SINR — varies with distance and fading since ICI is a fixed floor
sinr = sig_power / (noise_pwr + ici_power);
sinr = max(sinr, 10^(-10/10));    % floor: -10 dB
sinr = min(sinr, 10^(30/10));     % cap:    30 dB

end
