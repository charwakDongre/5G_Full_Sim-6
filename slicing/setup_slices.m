function slices = setup_slices(cfg)
% setup_slices.m - Define eMBB and mMTC network slices (3GPP TS 28.530)

slices.eMBB.name           = 'eMBB';
slices.eMBB.SST            = 1;
slices.eMBB.user_type      = 1;
slices.eMBB.RB_quota       = floor(cfg.num_RBs * cfg.eMBB_RB_fraction);
slices.eMBB.delay_max      = cfg.H2H_delay_max;
slices.eMBB.priority       = 1;
slices.eMBB.QCI_5QI        = 9;
slices.eMBB.min_tp_bps     = cfg.eMBB_min_tp_bps;

slices.mMTC.name           = 'mMTC';
slices.mMTC.SST            = 3;
slices.mMTC.user_type      = 2;
slices.mMTC.RB_quota       = floor(cfg.num_RBs * cfg.mMTC_RB_fraction);
slices.mMTC.delay_max      = cfg.M2M_delay_max;
slices.mMTC.priority       = 1;
slices.mMTC.QCI_5QI        = 79;
slices.mMTC.min_tp_bps     = cfg.mMTC_min_tp_bps;

total_quota = slices.eMBB.RB_quota + slices.mMTC.RB_quota;
slices.shared_pool = cfg.num_RBs - total_quota;

if total_quota > cfg.num_RBs
    error('Slice RB quotas exceed total RBs.');
end

fprintf('  [Slicing] eMBB: %d RBs | mMTC: %d RBs | Shared pool: %d RBs\n', ...
        slices.eMBB.RB_quota, slices.mMTC.RB_quota, slices.shared_pool);
end
