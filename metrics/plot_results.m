function plot_results(cfg, results, metrics)
% plot_results.m - Full simulation results: 12-panel figure

h2h   = (results.user_types == 1);
m2m   = (results.user_types == 2);
t_ms  = (1:cfg.num_TTI) * cfg.TTI_duration * 1000;
win   = 30;   % smoothing window

figure('Name','5G Full Sim Results','NumberTitle','off','Position',[50 50 1600 950]);

%% 1: RB Share Over Time
subplot(3,4,1);
rb_H2H = sum(results.allocated_RBs(:,h2h),2);
rb_M2M = sum(results.allocated_RBs(:,m2m),2);
rb_tot = max(rb_H2H+rb_M2M,1);
plot(t_ms, movmean(rb_H2H./rb_tot*100,win),'b-','LineWidth',1.5); hold on;
plot(t_ms, movmean(rb_M2M./rb_tot*100,win),'r--','LineWidth',1.5);
yline(50,'k:','Equal','LineWidth',1);
xlabel('Time (ms)'); ylabel('RB Share (%)'); title('Slice RB Share');
legend('eMBB','mMTC'); ylim([0 100]); grid on;

%% 2: Slice Competition - RBs from Shared Pool
subplot(3,4,2);
shared_pool = cfg.num_RBs * (1-cfg.eMBB_RB_fraction-cfg.mMTC_RB_fraction);
guaranteed_H2H = cfg.num_RBs * cfg.eMBB_RB_fraction;
guaranteed_M2M = cfg.num_RBs * cfg.mMTC_RB_fraction;
extra_H2H = max(rb_H2H - guaranteed_H2H, 0);
extra_M2M = max(rb_M2M - guaranteed_M2M, 0);
area(t_ms, [movmean(extra_H2H,win), movmean(extra_M2M,win)],'FaceAlpha',0.6);
xlabel('Time (ms)'); ylabel('Shared Pool RBs Won');
title('Slice Competition: Shared Pool');
legend('eMBB wins','mMTC wins'); grid on;

%% 3: Throughput Over Time
subplot(3,4,3);
tp_h2h = mean(results.throughput(:,h2h),2)/1e6;
tp_m2m = mean(results.throughput(:,m2m),2)/1e6;
plot(t_ms, movmean(tp_h2h,win),'b-','LineWidth',1.5); hold on;
plot(t_ms, movmean(tp_m2m,win),'r--','LineWidth',1.5);
yline(cfg.eMBB_min_tp_bps/1e6,'b:','eMBB SLA','LineWidth',1);
yline(cfg.mMTC_min_tp_bps/1e6,'r:','mMTC SLA','LineWidth',1);
xlabel('Time (ms)'); ylabel('Throughput (Mbps)'); title('Throughput vs SLA');
legend('eMBB','mMTC'); grid on;

%% 4: Delay Over Time
subplot(3,4,4);
dl_h2h = mean(results.delays(:,h2h),2)*1000;
dl_m2m = mean(results.delays(:,m2m),2)*1000;
plot(t_ms, movmean(dl_h2h,win),'b-','LineWidth',1.5); hold on;
plot(t_ms, movmean(dl_m2m,win),'r--','LineWidth',1.5);
yline(cfg.H2H_delay_max*1000,'b:','H2H limit'); yline(cfg.M2M_delay_max*1000,'r:','M2M limit');
xlabel('Time (ms)'); ylabel('Delay (ms)'); title('Packet Delay vs QoS Limit');
legend('eMBB','mMTC'); grid on;

%% 5: MCS Index Over Time (Link Adaptation)
subplot(3,4,5);
mcs_h2h = mean(results.mcs(:,h2h),2);
mcs_m2m = mean(results.mcs(:,m2m),2);
plot(t_ms, movmean(mcs_h2h,win),'b-','LineWidth',1.5); hold on;
plot(t_ms, movmean(mcs_m2m,win),'r--','LineWidth',1.5);
xlabel('Time (ms)'); ylabel('MCS Index (0-14)'); title('Link Adaptation (MCS)');
legend('eMBB','mMTC'); ylim([0 14]); grid on;

%% 6: HARQ Retransmission Count
subplot(3,4,6);
retx_h2h = mean(results.harq_retx(:,h2h),2);
retx_m2m = mean(results.harq_retx(:,m2m),2);
plot(t_ms, movmean(retx_h2h,win),'b-','LineWidth',1.5); hold on;
plot(t_ms, movmean(retx_m2m,win),'r--','LineWidth',1.5);
xlabel('Time (ms)'); ylabel('Avg HARQ Retx'); title('HARQ Retransmissions');
legend('eMBB (AM)','mMTC (UM)'); grid on;

%% 7: SINR CDF
subplot(3,4,7);
sinr_h2h_dB = 10*log10(results.sinr(:,h2h)+eps);
sinr_m2m_dB = 10*log10(results.sinr(:,m2m)+eps);
[f1,x1] = ecdf(sinr_h2h_dB(:)); [f2,x2] = ecdf(sinr_m2m_dB(:));
plot(x1,f1,'b-','LineWidth',1.5); hold on; plot(x2,f2,'r--','LineWidth',1.5);
xlabel('SINR (dB)'); ylabel('CDF'); title('SINR Distribution (3GPP 38.901)');
legend('eMBB','mMTC'); grid on;

%% 8: RRC State Distribution
subplot(3,4,8);
rrc_h2h = [metrics.rrc_state_dist_H2H; metrics.rrc_state_dist_M2M]' * 100;
b = bar(rrc_h2h,'grouped'); b(1).FaceColor='b'; b(2).FaceColor='r';
set(gca,'XTickLabel',{'IDLE','INACTIVE','CONNECTED'});
ylabel('Time in State (%)'); title('RRC State Distribution');
legend('eMBB','mMTC'); grid on;

%% 9: Queue Lengths
subplot(3,4,9);
q_h2h = mean(results.queue_lengths(:,h2h),2);
q_m2m = mean(results.queue_lengths(:,m2m),2);
plot(t_ms, movmean(q_h2h,win),'b-','LineWidth',1.5); hold on;
plot(t_ms, movmean(q_m2m,win),'r--','LineWidth',1.5);
xlabel('Time (ms)'); ylabel('Queue Length (pkts)'); title('Queue Lengths');
legend('eMBB','mMTC'); grid on;

%% 10: UE Mobility (positions)
subplot(3,4,10);
theta_c = linspace(0,2*pi,100);
plot(cfg.cell_radius_m*cos(theta_c), cfg.cell_radius_m*sin(theta_c),'k-'); hold on;
plot(0,0,'k^','MarkerSize',10,'MarkerFaceColor','k');
final_pos = results.positions(end,:,:);
for u=1:cfg.num_users
    px = squeeze(results.positions(:,u,1));
    py = squeeze(results.positions(:,u,2));
    if results.user_types(u)==1
        plot(px,py,'-','Color',[0 0.45 0.74 0.4]); plot(px(end),py(end),'bs','MarkerFaceColor','b');
    else
        plot(px(end),py(end),'r^','MarkerFaceColor','r');
    end
end
xlabel('x (m)'); ylabel('y (m)'); title('UE Positions (b=H2H, r=M2M)');
axis equal; grid on;

%% 11: Markov State
subplot(3,4,11);
stairs(t_ms, results.markov_states,'k-','LineWidth',1.2);
yticks([1 2 3]); yticklabels(cfg.state_names);
xlabel('Time (ms)'); ylabel('Load State'); title('Markov Chain State');
ylim([0.5 3.5]); grid on;

%% 12: SLA Summary Bar
subplot(3,4,12);
cats  = {'RB Share(%)','Throughput(Mbps)','Delay(ms)','Fairness','BLER(%)'};
h2h_v = [metrics.H2H_RB_share*100, metrics.H2H_avg_tp/1e6, ...
          metrics.H2H_avg_delay*1000, metrics.fairness_H2H, metrics.H2H_bler*100];
m2m_v = [metrics.M2M_RB_share*100, metrics.M2M_avg_tp/1e6, ...
          metrics.M2M_avg_delay*1000, metrics.fairness_M2M, metrics.M2M_bler*100];
b2 = bar([h2h_v;m2m_v]','grouped');
b2(1).FaceColor='b'; b2(2).FaceColor='r';
set(gca,'XTickLabel',cats,'XTickLabelRotation',20);
title('Final Summary'); legend('eMBB','mMTC'); grid on;

sgtitle('5G NR Full Simulation: eMBB vs mMTC Slice Competition Under Noise',...
        'FontSize',13,'FontWeight','bold');
end
