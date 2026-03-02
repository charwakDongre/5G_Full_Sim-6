function [rlc, pdus_sent, bytes_delivered] = rlc_process(cfg, rlc, user_idx, ...
                                              allocated_RBs, mcs_bits_per_RB, ...
                                              user_type, harq_decoded)
% rlc_process.m
% RLC layer: segments SDUs into PDUs, manages SN, handles AM/UM modes.
%
% AM mode (H2H): tracks SN, supports reordering/retransmission
% UM mode (M2M): no retransmission, lower overhead, fire-and-forget
%
% RLC struct:
%   .tx_buffer   {num_users}   bytes waiting in RLC buffer
%   .SN          [1 x users]   next sequence number to assign
%   .window      [1 x users]   AM window size (AM only)
%   .bytes_acked [1 x users]   cumulative bytes ACKed (AM)

header_bytes = cfg.RLC_PDU_header;
if user_type == 1
    sn_bits = cfg.RLC_SN_bits_AM;   % AM: 12-bit SN
else
    sn_bits = cfg.RLC_SN_bits_UM;   % UM: 6-bit SN
end

% Available payload capacity this TTI (bits -> bytes, minus RLC header)
capacity_bits  = allocated_RBs * mcs_bits_per_RB;
capacity_bytes = floor(capacity_bits / 8) - header_bytes;
capacity_bytes = max(capacity_bytes, 0);

% How much data is in buffer
available = rlc.tx_buffer(user_idx);

if harq_decoded
    % Successful decode: remove delivered bytes from buffer
    bytes_delivered          = min(available, capacity_bytes);
    rlc.tx_buffer(user_idx)  = max(available - bytes_delivered, 0);
    pdus_sent                = max(floor(bytes_delivered / 100), 0);
    rlc.bytes_acked(user_idx)= rlc.bytes_acked(user_idx) + bytes_delivered;
else
    bytes_delivered = 0;
    pdus_sent       = 0;
    % AM mode: data stays in buffer for retransmission
    % UM mode: data is dropped (no retx)
    if user_type == 2
        drop = min(available, capacity_bytes);
        rlc.tx_buffer(user_idx) = max(available - drop, 0);
    end
end

% Advance sequence number
rlc.SN(user_idx) = mod(rlc.SN(user_idx) + pdus_sent, 2^sn_bits);

end
