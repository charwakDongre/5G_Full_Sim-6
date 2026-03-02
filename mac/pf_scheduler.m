function [allocated_RBs, avg_throughput] = pf_scheduler(cfg, sinr, ...
                            avg_throughput, queue_lengths, ...
                            user_types, state, weights, max_RBs)
% pf_scheduler.m - Weighted Proportional Fair Scheduler
% Runs within a slice budget (max_RBs).

num_users = length(sinr);

% Instantaneous rate estimate per RB (bits/s)
instant_rate = cfg.bandwidth_RB * log2(1 + sinr);

% PF score
safe_avg = max(avg_throughput, 1e-6);
pf_score = weights .* (instant_rate ./ safe_avg);
pf_score(queue_lengths == 0) = 0;

% Greedy allocation within slice RB budget
allocated_RBs = zeros(1, num_users);
for rb = 1:max_RBs
    [~, best] = max(pf_score);
    if pf_score(best) == 0; break; end
    allocated_RBs(best)  = allocated_RBs(best) + 1;
    pf_score(best)       = pf_score(best) * 0.5;
end

% Update moving average throughput
actual_rate    = allocated_RBs .* instant_rate;
avg_throughput = cfg.PF_alpha * avg_throughput + (1-cfg.PF_alpha) * actual_rate;

end
