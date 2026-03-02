function [eMBB_RBs, mMTC_RBs] = allocate_slice_RBs(cfg, slices, ...
                                  queue_lengths, user_types, markov_state)
% allocate_slice_RBs.m
% Enforces slice RB isolation and distributes shared pool.
% This is where slice competition is observed: both slices fight
% for the shared 20% of RBs based on queue pressure.
%
% Under heavy load: M2M has much higher arrival rate (30 vs 10 pkts/TTI)
% -> M2M queue pressure dominates -> M2M wins more shared RBs
% -> eMBB SLA may degrade if shared pool is too small

h2h_idx = (user_types == 1);
m2m_idx = (user_types == 2);

% Queue pressure per slice
q_eMBB = mean(queue_lengths(h2h_idx));
q_mMTC = mean(queue_lengths(m2m_idx));
total_q = q_eMBB + q_mMTC;

shared_pool = slices.shared_pool;

if total_q > 0
    eMBB_shared = round(shared_pool * q_eMBB / total_q);
    mMTC_shared = shared_pool - eMBB_shared;
else
    eMBB_shared = floor(shared_pool / 2);
    mMTC_shared = shared_pool - eMBB_shared;
end

% Under heavy Markov state, apply pressure multiplier to show competition
if markov_state == 3
    % M2M bursts much harder in heavy state — amplify competition
    mMTC_pressure_boost = 1.5;
    total_boosted = q_eMBB + q_mMTC * mMTC_pressure_boost;
    if total_boosted > 0
        eMBB_shared = round(shared_pool * q_eMBB / total_boosted);
        mMTC_shared = shared_pool - eMBB_shared;
    end
end

eMBB_RBs = slices.eMBB.RB_quota + eMBB_shared;
mMTC_RBs = slices.mMTC.RB_quota + mMTC_shared;

end
