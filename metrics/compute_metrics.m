function metrics = compute_metrics(cfg, results)
% compute_metrics.m - Final performance metrics from full simulation

h2h = (results.user_types == 1);
m2m = (results.user_types == 2);

metrics.throughput_per_user   = mean(results.throughput, 1);
metrics.H2H_avg_tp            = mean(metrics.throughput_per_user(h2h));
metrics.M2M_avg_tp            = mean(metrics.throughput_per_user(m2m));

metrics.delay_per_user        = mean(results.delays, 1);
metrics.H2H_avg_delay         = mean(metrics.delay_per_user(h2h));
metrics.M2M_avg_delay         = mean(metrics.delay_per_user(m2m));

metrics.H2H_qos_rate          = mean(mean(results.qos_satisfied(:,h2h)));
metrics.M2M_qos_rate          = mean(mean(results.qos_satisfied(:,m2m)));

tp_h2h = metrics.throughput_per_user(h2h);
tp_m2m = metrics.throughput_per_user(m2m);
metrics.fairness_H2H = (sum(tp_h2h)^2) / (length(tp_h2h)*sum(tp_h2h.^2)+eps);
metrics.fairness_M2M = (sum(tp_m2m)^2) / (length(tp_m2m)*sum(tp_m2m.^2)+eps);

rb_H2H = sum(results.allocated_RBs(:,h2h), 2);
rb_M2M = sum(results.allocated_RBs(:,m2m), 2);
rb_tot = max(rb_H2H + rb_M2M, 1);
metrics.H2H_RB_share  = mean(rb_H2H ./ rb_tot);
metrics.M2M_RB_share  = mean(rb_M2M ./ rb_tot);

metrics.H2H_avg_sinr_dB = 10*log10(mean(mean(results.sinr(:,h2h)))+eps);
metrics.M2M_avg_sinr_dB = 10*log10(mean(mean(results.sinr(:,m2m)))+eps);

metrics.H2H_avg_mcs   = mean(mean(results.mcs(:,h2h)));
metrics.M2M_avg_mcs   = mean(mean(results.mcs(:,m2m)));

metrics.H2H_harq_retx = mean(mean(results.harq_retx(:,h2h)));
metrics.M2M_harq_retx = mean(mean(results.harq_retx(:,m2m)));
metrics.M2M_harq_retx = mean(mean(results.harq_retx(:,m2m)));

metrics.H2H_bler      = mean(mean(results.bler(:,h2h)));
metrics.M2M_bler      = mean(mean(results.bler(:,m2m)));

metrics.sla_eMBB_violations = sum(~results.sla_eMBB);
metrics.sla_mMTC_violations = sum(~results.sla_mMTC);

for s = 1:cfg.num_states
    metrics.state_frac(s) = mean(results.markov_states == s);
end

metrics.rrc_state_dist_H2H = zeros(1,3);
metrics.rrc_state_dist_M2M = zeros(1,3);
for s = 0:2
    metrics.rrc_state_dist_H2H(s+1) = mean(mean(results.rrc_states(:,h2h)==s));
    metrics.rrc_state_dist_M2M(s+1) = mean(mean(results.rrc_states(:,m2m)==s));
end
end
