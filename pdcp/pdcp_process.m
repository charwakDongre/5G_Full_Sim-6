function [pdcp, bytes_out] = pdcp_process(cfg, pdcp, user_idx, ...
                                           bytes_in, user_type)
% pdcp_process.m
% PDCP layer: adds header, applies ROHC header compression, manages SN.
%
% H2H: 3-byte PDCP header (12-bit SN), ROHC compresses IP headers
% M2M: 2-byte PDCP header (short SN), minimal overhead for small packets
%
% PDCP struct:
%   .SN           [1 x users]  PDCP sequence number
%   .rohc_ctx     [1 x users]  ROHC context established flag
%   .bytes_tx     [1 x users]  total bytes transmitted
%   .overhead     [1 x users]  cumulative header overhead bytes

if user_type == 1
    header = cfg.PDCP_header_H2H;   % 3 bytes
else
    header = cfg.PDCP_header_M2M;   % 2 bytes
end

%% ROHC Header Compression
% First packet: send full IP header (~40 bytes for IPv6)
% After context established: compressed to 1-3 bytes
if cfg.ROHC_enabled
    if pdcp.rohc_ctx(user_idx) == 0
        % Context initialization — full header
        ip_overhead = 40;
        pdcp.rohc_ctx(user_idx) = 1;
    else
        % Compressed header
        ip_overhead = 2;
    end
else
    ip_overhead = 40;
end

%% Add PDCP header and IP overhead to outgoing bytes
bytes_out = bytes_in + header + ip_overhead;
bytes_out = max(bytes_out, 0);

% Update stats
pdcp.SN(user_idx)        = mod(pdcp.SN(user_idx) + 1, 2^cfg.PDCP_SN_bits);
pdcp.bytes_tx(user_idx)  = pdcp.bytes_tx(user_idx) + bytes_out;
pdcp.overhead(user_idx)  = pdcp.overhead(user_idx) + header + ip_overhead;

end
