function cfg = system_config()
% system_config.m - Master configuration for full 5G NR simulation
% Scenario: Mixed H2H (eMBB) + M2M (mMTC) in single urban macro cell

%% NETWORK TOPOLOGY
cfg.num_gNB          = 1;
cfg.num_H2H          = 50;
cfg.num_M2M          = 50;
cfg.num_users        = cfg.num_H2H + cfg.num_M2M;
cfg.cell_radius_m    = 500;
cfg.BS_height_m      = 25;
cfg.UE_height_m      = 1.5;
%% 5G NR PHY PARAMETERS
cfg.carrier_freq_GHz = 3.5;
cfg.numerology       = 0;
cfg.SCS_kHz          = 15 * 2^cfg.numerology;
cfg.num_RBs          = 100;
cfg.num_subcarriers  = 12;
cfg.total_subcarriers= cfg.num_RBs * cfg.num_subcarriers;
cfg.CP_length_us     = 4.7;
cfg.TTI_duration     = 1e-3;
cfg.num_TTI          = 2000;   % Extended for statistical confidence
cfg.bandwidth_RB     = 180e3;
%% MASSIVE MIMO
cfg.num_TX_antennas  = 64;
cfg.num_RX_antennas  = 2;
cfg.num_layers       = 2;
%% CHANNEL (3GPP TR 38.901 UMa)
cfg.shadow_std_dB    = 7.8;
cfg.rayleigh_sigma   = 1/sqrt(2);
cfg.AWGN_variance    = 1e-13;
cfg.ici_fraction     = 0.10;
cfg.noise_figure_dB  = 7;
cfg.enable_AWGN      = true;
cfg.enable_Rayleigh  = true;
cfg.enable_Shadow    = true;
cfg.tx_power_dBm     = 23;
cfg.tx_power_W       = 10^((23-30)/10);
%% UE MOBILITY
cfg.UE_speed_H2H_ms  = 3 * 1000/3600;   % 3 km/h pedestrian
cfg.UE_speed_M2M_ms  = 0;               % Static IoT (set >0 for mobile M2M scenarios)
%% MAC - MCS TABLE (3GPP TS 38.214 Table 5.1.3.1-1 simplified)
% Columns: [MCS_index, modulation_order, code_rate, bits_per_RB]
cfg.MCS_table = [
    0,  2, 0.12,  29;
    1,  2, 0.19,  46;
    2,  2, 0.30,  74;
    3,  2, 0.44, 108;
    4,  2, 0.60, 147;
    5,  4, 0.37, 181;
    6,  4, 0.48, 233;
    7,  4, 0.60, 293;
    8,  4, 0.73, 357;
    9,  4, 0.85, 415;
   10,  6, 0.60, 440;
   11,  6, 0.65, 477;
   12,  6, 0.75, 553;
   13,  6, 0.85, 625;
   14,  6, 0.93, 658];
cfg.HARQ_max_retx    = 4;
cfg.HARQ_processes   = 8;
cfg.BLER_target      = 0.10;
%% RLC
cfg.RLC_mode_H2H     = 'AM';   % Acknowledged Mode
cfg.RLC_mode_M2M     = 'UM';   % Unacknowledged Mode
cfg.RLC_PDU_header   = 2;
cfg.RLC_SN_bits_AM   = 12;
cfg.RLC_SN_bits_UM   = 6;
%% PDCP
cfg.PDCP_header_H2H  = 3;
cfg.PDCP_header_M2M  = 2;
cfg.PDCP_SN_bits     = 12;
cfg.ROHC_enabled     = true;
%% RRC STATES: 0=IDLE 1=INACTIVE 2=CONNECTED
cfg.RRC_inactivity_timer = 20;
cfg.RRC_setup_delay      = 5;
cfg.RRC_resume_delay     = 2;
%% NETWORK SLICING (3GPP TS 28.530)
cfg.eMBB_RB_fraction = 0.40;
cfg.mMTC_RB_fraction = 0.40;
cfg.eMBB_min_tp_bps  = 1e6;
cfg.mMTC_min_tp_bps  = 100e3;
cfg.H2H_delay_max    = 100e-3;
cfg.M2M_delay_max    = 500e-3;
%% TRAFFIC / MARKOV
cfg.num_states        = 3;
cfg.state_names       = {'Light','Medium','Heavy'};
cfg.P_transition      = [0.7 0.2 0.1; 0.2 0.6 0.2; 0.1 0.3 0.6];
cfg.init_state_prob   = [0.5, 0.3, 0.2];
cfg.H2H_arrival       = [1  2   3];
cfg.M2M_arrival       = [1  3   5];
cfg.H2H_packet_bytes  = 1500;
cfg.M2M_packet_bytes  = 100;
cfg.queue_max         = 200;
cfg.H2H_service_rate  = [2  4   6];
cfg.M2M_service_rate  = [2  5   8];
%% SCHEDULER
cfg.w_H2H             = [1.0 1.0 1.0];
cfg.w_M2M             = [1.0 1.0 1.0];
cfg.PF_alpha          = 0.8;
cfg.relaxation_eps    = 0.05;
end
