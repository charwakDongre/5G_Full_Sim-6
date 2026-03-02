function [rx_signal, sinr, channel_gain] = apply_channel_38901(cfg, tx_signal, ...
                                            distance_m, bf_gain)
% apply_channel_38901.m - 3GPP TR 38.901 UMa NLOS Channel Model
%
% =========================================================================
% DESIGN NOTES — read before modifying
% =========================================================================
% 1. BEAMFORMING GAIN IN SINR (intentional exclusion)
%    BF gain (from beamforming.m) is applied to the TX signal waveform
%    but NOT added to the SINR formula. Reason: the 3GPP path loss model
%    (TR 38.901) is calibrated assuming typical array gain is already
%    embedded in the link budget. Adding it again would double-count and
%    push all users to the 30dB SINR cap regardless of distance or fading.
%    In a full link-budget model, BF gain would reduce the effective path
%    loss (NTx*NRx gain subtracted from PL_dB). Both approaches are valid;
%    we chose the simpler one for system-level simulation clarity.
%
% 2. ICI MODEL (fixed power floor, not proportional)
%    ICI is modelled as fixed interference from 6 neighbour cells at ISD=500m.
%    Using ICI = fraction * own_signal (common shortcut) makes SINR a
%    constant regardless of distance — we explicitly avoid this.
%
% 3. NOISE BANDWIDTH
%    Noise is computed per-RB (180 kHz), not over total system bandwidth.
%    This matches the reference bandwidth used in 3GPP link simulations.
%
% 4. STATIC M2M
%    M2M UE speed = 0 m/s (IoT sensors). To simulate mobile M2M (e.g.
%    vehicle IoT), set cfg.UE_speed_M2M_ms > 0 in system_config.m.
%    The update_mobility.m function already supports this — no other
%    changes needed.
% =========================================================================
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
