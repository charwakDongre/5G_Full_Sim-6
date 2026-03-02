function [harq, decoded, bler] = harq_process(harq, user_idx, sinr, mcs_idx, cfg)
% harq_process.m
% Manages HARQ (Hybrid ARQ) state machine per user.
% Implements Chase Combining: re-transmissions are soft-combined.
%
% HARQ struct fields:
%   .retx_count   [1 x num_users]  current retransmission count
%   .buffer       {num_users}      soft buffer for chase combining
%   .process_id   [1 x num_users]  active HARQ process (0..7)
%   .pending_ack  [1 x num_users]  waiting for ACK
%
% Returns:
%   harq     - updated HARQ state
%   decoded  - true if packet decoded successfully this TTI
%   bler     - instantaneous BLER estimate

%% BLER Model: sigmoid fit to AWGN BLER curves
% BLER(sinr) ~ 1 / (1 + exp(slope*(sinr_dB - sinr_threshold)))
sinr_dB         = 10*log10(max(sinr, 1e-10));

% MCS-dependent SINR threshold and slope
mcs_thresholds  = [-6.7,-4.7,-2.3,0.2,2.4,4.3,5.9,8.1,10.3,11.7,...
                   14.1,16.3,18.7,21.0,22.7];
slope           = 1.5;
threshold       = mcs_thresholds(min(mcs_idx+1, length(mcs_thresholds)));
bler            = 1 / (1 + exp(slope * (sinr_dB - threshold)));
bler            = min(max(bler, 0), 1);

%% Chase Combining gain: each retx improves effective SINR by ~3dB
retx = harq.retx_count(user_idx);
effective_sinr_dB = sinr_dB + 3 * retx;   % combining gain
effective_bler    = 1 / (1 + exp(slope * (effective_sinr_dB - threshold)));

%% Decode attempt
decoded = rand() > effective_bler;   % stochastic decode

if decoded
    harq.retx_count(user_idx)  = 0;
    harq.pending_ack(user_idx) = 0;
else
    if harq.retx_count(user_idx) < cfg.HARQ_max_retx
        harq.retx_count(user_idx)  = harq.retx_count(user_idx) + 1;
        harq.pending_ack(user_idx) = 1;   % NACK -> schedule retx
    else
        % Max retx reached: discard packet
        harq.retx_count(user_idx)  = 0;
        harq.pending_ack(user_idx) = 0;
        decoded = false;
    end
end

% Advance HARQ process round-robin
harq.process_id(user_idx) = mod(harq.process_id(user_idx), cfg.HARQ_processes) + 1;

end
