function rx_symbols = receive_ofdm(cfg, rx_signal)
% receive_ofdm.m
% Demodulates received OFDM signal: remove CP -> FFT -> extract subcarriers.
%
% Inputs:
%   cfg       - system config
%   rx_signal - time-domain received signal
%
% Output:
%   rx_symbols - [num_subcarriers x 1] received freq-domain symbols

N_fft = cfg.total_subcarriers;
N_cp  = round(cfg.CP_length_us * 1e-6 * cfg.SCS_kHz * 1e3 * N_fft);

%% Remove Cyclic Prefix
if length(rx_signal) >= N_fft + N_cp
    useful = rx_signal(N_cp+1 : N_cp+N_fft);
else
    useful = [rx_signal; zeros(N_fft - length(rx_signal) + N_cp, 1)];
    useful = useful(N_cp+1 : N_cp+N_fft);
end

%% FFT (time -> freq domain)
rx_freq    = fftshift(fft(useful, N_fft)) / sqrt(N_fft);
rx_symbols = rx_freq;

end
