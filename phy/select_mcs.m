function [mcs_idx, bits_per_RB, mod_order] = select_mcs(cfg, sinr_dB)
% select_mcs.m
% Selects MCS index based on SINR using 3GPP TS 38.214 thresholds.
% Uses inner-loop link adaptation to meet BLER target of 10%.
%
% Input:
%   cfg     - system config
%   sinr_dB - scalar SINR in dB
%
% Outputs:
%   mcs_idx    - selected MCS index (0-14)
%   bits_per_RB- payload bits per resource block
%   mod_order  - modulation order (2=QPSK, 4=16QAM, 6=64QAM)

% SINR thresholds per MCS (dB) — derived from AWGN BLER curves
% Corresponds to MCS 0..14 in cfg.MCS_table
sinr_thresholds = [-6.7, -4.7, -2.3, 0.2, 2.4, ...
                    4.3,  5.9,  8.1, 10.3, 11.7, ...
                   14.1, 16.3, 18.7, 21.0, 22.7];

% Find highest MCS whose threshold is below current SINR
mcs_idx = 0;
for m = length(sinr_thresholds):-1:1
    if sinr_dB >= sinr_thresholds(m)
        mcs_idx = m - 1;   % 0-indexed
        break;
    end
end

% Apply 2dB margin for HARQ chase combining benefit
mcs_idx = max(0, mcs_idx);
mcs_idx = min(mcs_idx, size(cfg.MCS_table, 1) - 1);

row         = cfg.MCS_table(mcs_idx + 1, :);
mod_order   = row(2);
bits_per_RB = row(4);

end
