function [zI, zQ] = phaseRecoveryPLLQPSK(ztI, ztQ, dseta, Bn, fs)
%function [zsI, zsQ] = phaseRecoveryPLLQPSK(zI, ZQ)
%QPSK phase synchronization
%
%Input parameters
% zI, ZQ: unsynchronized phase symbols
% dseta: PLL parameter. Damping factor 
% Bn: PLL parameter. Noise BandWidth
%
%Output parameters
% zsI, zsQ: synchronized phase  symbols
%

%Computing the P-I loop-filter constants; k1 and k2
T=1/fs;
wn=Bn*T/( dseta+1/(4*dseta) );       %natural frequency 
k1 = 4*dseta*wn/(1+2*dseta*wn+wn^2); %k1
k2 = 4*wn^2/(1+2*dseta*wn+wn^2);     %k2

zt= ztI + 1j*ztQ;
q1=0;
q2=0;
s=exp(1j*q2);
vector_error = zeros(size(zt));
for i=1:length(zt)
    % Decisor
    zt(i)=zt(i)*conj(s);
    z=sign(real(zt(i)))+ 1j*sign(imag(zt(i)));
    
    % Error
    e=angle(zt(i)*conj(z));
    
    % Lazo
    u=k2*e+q1;
    v=k1*e+u;
    w=v+q2;
    s=exp(1j*q2);
    q1=u;           % Actualizacion variables de estado para el siguiente i
    q2=w;
    
    vector_error(i)=e;  % Para dibujat
end
zI = real(zt);
zQ = imag(zt);


% Dibujo de resultados

subplot(221); plot(ztI, ztQ,'b.')   % plot input constellation diagram
title('Entrada al PLL'); axis equal; grid
xlabel('I'); ylabel('Q');
vv=axis();
subplot(222); plot(zI, zQ,'b.')   % plot output constellation diagram
title('Salida'); grid; axis equal;
xlabel('I'); ylabel('Q');
axis(vv)
subplot(212); plot(rad2deg(vector_error));
ylim(max(abs(rad2deg(vector_error)))*[-1,1]);
title('Error de fase en PLL');
ylabel('(°)'); xlabel('muestras'); grid
sgtitle('Sincronismo de frecuencia.')




