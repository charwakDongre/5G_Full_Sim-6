function [queues, delays] = update_queues(cfg, queues, allocated_RBs, ...
                             user_types, state, harq_decoded)
% update_queues.m - Queue update with HARQ-aware service

num_users = cfg.num_users;
delays    = zeros(1, num_users);

for u = 1:num_users
    if user_types(u) == 1
        lambda       = cfg.H2H_arrival(state);
        service_rate = cfg.H2H_service_rate(state);
    else
        lambda       = cfg.M2M_arrival(state);
        service_rate = cfg.M2M_service_rate(state);
    end

    arrivals = poissrnd(lambda);

    % Service only happens if HARQ decoded successfully
    if harq_decoded(u)
        served = min(queues(u) + arrivals, allocated_RBs(u) * service_rate);
    else
        served = 0;   % HARQ NACK: nothing served this TTI
    end

    queues(u) = min(max(queues(u) + arrivals - served, 0), cfg.queue_max);

    % Delay via Little's Law
    if lambda > 0
        delays(u) = (queues(u) / lambda) * cfg.TTI_duration;
    end
end
end
