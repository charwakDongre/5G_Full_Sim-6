function [sla_ok, report] = check_slice_sla(cfg, slices, avg_tp, avg_delay, user_types)
% check_slice_sla.m - Checks SLA compliance per slice each TTI

h2h_idx = (user_types == 1);
m2m_idx = (user_types == 2);

tp_eMBB    = mean(avg_tp(h2h_idx));
tp_mMTC    = mean(avg_tp(m2m_idx));
dl_eMBB    = mean(avg_delay(h2h_idx));
dl_mMTC    = mean(avg_delay(m2m_idx));

report.tp_eMBB    = tp_eMBB;
report.tp_mMTC    = tp_mMTC;
report.delay_eMBB = dl_eMBB;
report.delay_mMTC = dl_mMTC;

sla_ok.eMBB_tp    = tp_eMBB  >= slices.eMBB.min_tp_bps;
sla_ok.eMBB_delay = dl_eMBB  <= slices.eMBB.delay_max;
sla_ok.mMTC_tp    = tp_mMTC  >= slices.mMTC.min_tp_bps;
sla_ok.mMTC_delay = dl_mMTC  <= slices.mMTC.delay_max;
sla_ok.eMBB       = sla_ok.eMBB_tp && sla_ok.eMBB_delay;
sla_ok.mMTC       = sla_ok.mMTC_tp && sla_ok.mMTC_delay;

end
