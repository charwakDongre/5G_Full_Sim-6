function [tx_signal, resource_grid] = generate_ofdm(cfg, data_symbols)
% generate_ofdm.m
% Generates OFDM waveform from data symbols using IFFT.
% Maps symbols onto 5G NR resource grid (subcarriers x OFDM symbols).
%
% Inputs:
%   cfg         - system config
%   data_symbols- [num_subcarriers x 1] complex QAM symbols
%
% Outputs:
%   tx_signal     - time-domain OFDM signal after IFFT + CP
%   resource_grid - [subcarriers x 1] freq-domain resource grid

N_fft  = cfg.total_subcarriers;   % FFT size = total subcarriers (240)
N_cp   = round(cfg.CP_length_us * 1e-6 * cfg.SCS_kHz * 1e3 * N_fft);

%% Map data symbols onto resource grid
resource_grid = zeros(N_fft, 1);

% Guard bands: centre-pack the active subcarriers
guard    = floor((N_fft - N_fft) / 2);   % zero guard (no oversampling here)
active   = (1:N_fft);
resource_grid(active) = data_symbols(1:N_fft);

% DC subcarrier = 0 (5G NR does not use DC)
resource_grid(ceil(N_fft/2)) = 0;

%% IFFT (freq -> time domain)
time_signal = ifft(ifftshift(resource_grid), N_fft) * sqrt(N_fft);

%% Add Cyclic Prefix
cp_samples  = time_signal(end - N_cp + 1 : end);
tx_signal   = [cp_samples; time_signal];

end
