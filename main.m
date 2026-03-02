% main.m
% Full 5G NR Simulation: eMBB vs mMTC Slice Competition Under Noise
%
% Protocol stack (top-down each TTI):
%   RRC  -> connection state management
%   PDCP -> header compression (ROHC)
%   RLC  -> segmentation, AM/UM mode
%   MAC  -> MCS selection, PF scheduling, HARQ
%   PHY  -> OFDM, beamforming, 3GPP TR 38.901 channel
%
% Slicing: eMBB (H2H) and mMTC (M2M) compete for shared RB pool.

clear; clc; close all;
rng(42);

%% =========================================================================
%  SETUP
% =========================================================================
addpath(genpath('.'));
cfg    = system_config();
slices = setup_slices(cfg);
N      = cfg.num_TTI;
U      = cfg.num_users;

fprintf('=============================================================\n');
fprintf('  5G NR Full Simulation\n');
fprintf('  PHY: OFDM + Massive MIMO (%dx%d) + TR38.901 @ %.1fGHz\n',...
        cfg.num_TX_antennas, cfg.num_RX_antennas, cfg.carrier_freq_GHz);
fprintf('  MAC: PF Scheduler + HARQ (%d proc) + Link Adaptation\n',...
        cfg.HARQ_processes);
fprintf('  RLC: AM(H2H) / UM(M2M) | PDCP: ROHC=%d\n', cfg.ROHC_enabled);
fprintf('  RRC: IDLE/INACTIVE/CONNECTED state machine\n');
fprintf('  Slices: eMBB=%d%% + mMTC=%d%% + Shared=%d%%\n',...
        cfg.eMBB_RB_fraction*100, cfg.mMTC_RB_fraction*100,...
        round((1-cfg.eMBB_RB_fraction-cfg.mMTC_RB_fraction)*100));
fprintf('=============================================================\n\n');

%% =========================================================================
%  INITIALIZATION
% =========================================================================
user_types = [ones(1,cfg.num_H2H), 2*ones(1,cfg.num_M2M)];

% Initial UE positions (random within cell)
angles    = 2*pi*rand(1,U);
radii     = 50 + (cfg.cell_radius_m-50)*rand(1,U);
positions = [radii.*cos(angles); radii.*sin(angles)]';   % [U x 2]
distances = radii;
aod       = angles * 180/pi;

% Markov state
state     = find(rand() <= cumsum(cfg.init_state_prob), 1, 'first');

% Per-layer state structs
weights        = ones(1,U);
avg_throughput = 1e3 * ones(1,U);
queues         = zeros(1,U);

harq.retx_count  = zeros(1,U);
harq.process_id  = ones(1,U);
harq.pending_ack = zeros(1,U);

rlc.tx_buffer    = zeros(1,U);
rlc.SN           = zeros(1,U);
rlc.bytes_acked  = zeros(1,U);

pdcp.SN          = zeros(1,U);
pdcp.rohc_ctx    = zeros(1,U);
pdcp.bytes_tx    = zeros(1,U);
pdcp.overhead    = zeros(1,U);

rrc.state           = zeros(1,U);   % all start IDLE
rrc.inactivity_ctr  = zeros(1,U);
rrc.setup_ctr       = zeros(1,U);
rrc.state_log       = zeros(U,N);

%% Pre-allocate results
results.allocated_RBs = zeros(N,U);
results.throughput    = zeros(N,U);
results.delays        = zeros(N,U);
results.queue_lengths = zeros(N,U);
results.qos_satisfied = false(N,U);
results.sinr          = zeros(N,U);
results.mcs           = zeros(N,U);
results.harq_retx     = zeros(N,U);
results.bler          = zeros(N,U);
results.rrc_states    = zeros(N,U);
results.markov_states = zeros(N,1);
results.eMBB_RBs      = zeros(N,1);
results.mMTC_RBs      = zeros(N,1);
results.sla_eMBB      = false(N,1);
results.sla_mMTC      = false(N,1);
results.positions     = zeros(N,U,2);
results.user_types    = user_types;

allocated_RBs  = zeros(1,U);
harq_decoded   = false(1,U);
bler_per_user  = zeros(1,U);

%% =========================================================================
%  MAIN SIMULATION LOOP
% =========================================================================
fprintf('Running simulation...\n');

for t = 1:N

    %% (1) MARKOV STATE TRANSITION
    if t > 1
        state = markov_transition(cfg, state);
    end
    results.markov_states(t) = state;

    %% (2) UE MOBILITY
    [distances, positions, aod] = update_mobility(cfg, positions, user_types);
    results.positions(t,:,:)   = positions;

    %% (3) PHY: Channel + OFDM + Beamforming
    sinr_all  = zeros(1,U);
    mcs_all   = zeros(1,U);
    bits_all  = zeros(1,U);

    % CSI feedback error: gNB estimates AoD with ~3 degree std error
    % This is realistic - perfect CSI is never available in practice
    csi_error_deg = 3.0 * randn(1,U);
    aod_estimated = aod + csi_error_deg;

    for u = 1:U
        % --- OFDM Transmitter (PHY DL): IFFT + Cyclic Prefix ---
        raw_symbols    = (2*randi([0 1], cfg.total_subcarriers, 1)-1) + ...
                         1j*(2*randi([0 1], cfg.total_subcarriers, 1)-1);
        [tx_signal, ~] = generate_ofdm(cfg, raw_symbols);

        % --- Beamforming: angle-dependent array gain ---
        [tx_bf, bf_gain] = beamforming(cfg, tx_signal, aod_estimated(u), aod(u));

        % --- 3GPP TR 38.901 Channel ---
        % NOTE: BF gain intentionally excluded from SINR (see apply_channel_38901.m).
        % In a real system, beamforming gain improves received SNR and is captured
        % through higher effective Ec/No in the link budget. Here we model it
        % separately to avoid double-counting with the path loss calibration.
        [rx_signal, sinr_u, ~] = apply_channel_38901(cfg, tx_bf(:,1), distances(u), bf_gain);

        % --- OFDM Receiver (PHY UL feedback path): Remove CP + FFT ---
        rx_symbols  = receive_ofdm(cfg, rx_signal);   %#ok<NASGU>
        % rx_symbols would feed channel estimation / equalizer in full impl.
        % Here SINR is computed analytically (standard in system-level sims).

        sinr_all(u) = sinr_u;

        % --- Link Adaptation: MCS from measured SINR ---
        sinr_dB_u         = 10*log10(sinr_u);
        [mcs_u, bits_u, ~]= select_mcs(cfg, sinr_dB_u);
        mcs_all(u)        = mcs_u;
        bits_all(u)       = bits_u;
    end

    %% (4) RRC: manage connection states
    rrc_overhead = zeros(1,U);
    for u = 1:U
        has_data              = queues(u) > 0 || ...
                                poissrnd(cfg.H2H_arrival(state)*(user_types(u)==1) + ...
                                         cfg.M2M_arrival(state)*(user_types(u)==2)) > 0;
        [rrc, oh]             = rrc_manager(cfg, rrc, u, has_data, t);
        rrc_overhead(u)       = oh;
    end
    results.rrc_states(t,:) = rrc.state;

    %% (5) SLICING: allocate RBs to each slice
    [eMBB_RBs, mMTC_RBs] = allocate_slice_RBs(cfg, slices, queues, user_types, state);
    results.eMBB_RBs(t)  = eMBB_RBs;
    results.mMTC_RBs(t)  = mMTC_RBs;

    %% (6) MAC: PF scheduling within each slice
    h2h_idx = find(user_types == 1);
    m2m_idx = find(user_types == 2);

    % eMBB slice scheduling
    [rb_eMBB, avg_throughput(h2h_idx)] = pf_scheduler(cfg, ...
        sinr_all(h2h_idx), avg_throughput(h2h_idx), ...
        queues(h2h_idx), user_types(h2h_idx), state, weights(h2h_idx), eMBB_RBs);

    % mMTC slice scheduling
    [rb_mMTC, avg_throughput(m2m_idx)] = pf_scheduler(cfg, ...
        sinr_all(m2m_idx), avg_throughput(m2m_idx), ...
        queues(m2m_idx), user_types(m2m_idx), state, weights(m2m_idx), mMTC_RBs);

    allocated_RBs(h2h_idx) = rb_eMBB;
    allocated_RBs(m2m_idx) = rb_mMTC;

    % Zero out RBs for users in RRC setup (can't transmit yet)
    allocated_RBs = allocated_RBs .* (1 - rrc_overhead);

    %% (7) MAC: HARQ per user
    for u = 1:U
        [harq, harq_decoded(u), bler_per_user(u)] = harq_process(...
            harq, u, sinr_all(u), mcs_all(u), cfg);
    end

    %% (8) RLC: segment and deliver
    for u = 1:U
        [rlc, ~, ~] = rlc_process(cfg, rlc, u, allocated_RBs(u), ...
                                   bits_all(u), user_types(u), harq_decoded(u));
    end

    %% (9) PDCP: header + compression
    for u = 1:U
        bytes_rlc  = allocated_RBs(u) * floor(bits_all(u)/8);
        [pdcp, ~]  = pdcp_process(cfg, pdcp, u, bytes_rlc, user_types(u));
    end

    %% (10) QUEUING: update with HARQ-aware service
    [queues, delays] = update_queues(cfg, queues, allocated_RBs, ...
                                     user_types, state, harq_decoded);

    %% (11) QoS CHECK
    qos_ok = true(1,U);
    for u = 1:U
        if user_types(u)==1; lim=cfg.H2H_delay_max; else; lim=cfg.M2M_delay_max; end
        qos_ok(u) = delays(u) <= lim;
    end

    %% (12) SLA CHECK per slice
    [sla_ok, ~] = check_slice_sla(cfg, slices, avg_throughput, delays, user_types);
    results.sla_eMBB(t) = sla_ok.eMBB;
    results.sla_mMTC(t) = sla_ok.mMTC;

    %% STORE RESULTS
    results.allocated_RBs(t,:) = allocated_RBs;
    results.throughput(t,:)    = allocated_RBs .* cfg.bandwidth_RB .* log2(1+sinr_all);
    results.delays(t,:)        = delays;
    results.queue_lengths(t,:) = queues;
    results.qos_satisfied(t,:) = qos_ok;
    results.sinr(t,:)          = sinr_all;
    results.mcs(t,:)           = mcs_all;
    results.harq_retx(t,:)     = harq.retx_count;
    results.bler(t,:)          = bler_per_user;

    if mod(t,100)==0
        fprintf('  TTI %3d/%d | State:%-6s | eMBB:%2dRB SINR:%.1fdB MCS:%d | mMTC:%2dRB SINR:%.1fdB MCS:%d\n',...
                t, N, cfg.state_names{state},...
                eMBB_RBs, mean(10*log10(sinr_all(h2h_idx))), round(mean(mcs_all(h2h_idx))),...
                mMTC_RBs, mean(10*log10(sinr_all(m2m_idx))), round(mean(mcs_all(m2m_idx))));
    end
end

fprintf('\nSimulation complete.\n\n');

%% =========================================================================
%  METRICS + OUTPUT
% =========================================================================
results.rrc_states = rrc.state_log';
metrics = compute_metrics(cfg, results);

fprintf('=============================================================\n');
fprintf('  FINAL RESULTS\n');
fprintf('  Metric                   eMBB(H2H)   mMTC(M2M)\n');
fprintf('  %-24s %-11.2f %-11.2f\n','RB Share (%)',...
        metrics.H2H_RB_share*100, metrics.M2M_RB_share*100);
fprintf('  %-24s %-11.3f %-11.3f\n','Avg Throughput (Mbps)',...
        metrics.H2H_avg_tp/1e6, metrics.M2M_avg_tp/1e6);
fprintf('  %-24s %-11.3f %-11.3f\n','Avg Delay (ms)',...
        metrics.H2H_avg_delay*1000, metrics.M2M_avg_delay*1000);
fprintf('  %-24s %-11.2f %-11.2f\n','QoS Rate (%)',...
        metrics.H2H_qos_rate*100, metrics.M2M_qos_rate*100);
fprintf('  %-24s %-11.4f %-11.4f\n','Jain Fairness',...
        metrics.fairness_H2H, metrics.fairness_M2M);
fprintf('  %-24s %-11.2f %-11.2f\n','Avg SINR (dB)',...
        metrics.H2H_avg_sinr_dB, metrics.M2M_avg_sinr_dB);
fprintf('  %-24s %-11.2f %-11.2f\n','Avg MCS Index',...
        metrics.H2H_avg_mcs, metrics.M2M_avg_mcs);
fprintf('  %-24s %-11.4f %-11.4f\n','Avg BLER',...
        metrics.H2H_bler, metrics.M2M_bler);
fprintf('  %-24s %-11.2f %-11.2f\n','HARQ Retx (avg)',...
        metrics.H2H_harq_retx, metrics.M2M_harq_retx);
fprintf('-------------------------------------------------------------\n');
fprintf('  SLA VIOLATIONS: eMBB=%d/%d TTIs | mMTC=%d/%d TTIs\n',...
        metrics.sla_eMBB_violations, N, metrics.sla_mMTC_violations, N);
fprintf('=============================================================\n');

plot_results(cfg, results, metrics);

%% Helper
function new_state = markov_transition(cfg, state)
    row       = cfg.P_transition(state,:);
    new_state = find(rand() <= cumsum(row), 1,'first');
end
