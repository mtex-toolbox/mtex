function member = minimizeTwins(model,z,H,k) %#ok<INUSD>
% placeholder minimiser of E2: every child on its best member

[~,member] = min(model.misfit(1:numel(z),H(z)),[],2);

end
