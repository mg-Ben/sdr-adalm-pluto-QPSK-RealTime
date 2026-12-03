function [s] = AGC(r, mu, initial_a)
    a = zeros(size(r));
    s = zeros(size(r));
    e = zeros(size(r));
    % System initialization:
    a(1) = mu*e(1) + initial_a;
    for i=2:length(r)
        e(i) = 1 - abs(s(i-1))^2;
        a(i) = mu*e(i) + a(i-1);
        s(i) = r(i)*a(i);
    end
    figure;
    subplot(311);
    plot(real(r)); hold on; plot(real(s)); hold off;
    legend('Input signal', 'Output signal');
    title('Output signal (I) and Input signal (I)')
    subplot(312);
    plot(imag(r)); hold on; plot(imag(s)); hold off;
    legend('Input signal', 'Output signal');
    title('Output signal (Q) and Input signal (Q)')
    subplot(313);
    plot(a);
    title('Gain')
end