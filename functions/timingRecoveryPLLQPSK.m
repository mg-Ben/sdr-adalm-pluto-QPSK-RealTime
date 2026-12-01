function [zI, zQ]=timingRecoveryPLLQPSK(xI, xQ, M, dseta, Bn, fs)
%function xs=timingRecoveryPLL(x)
%Timing synchronization for the ideal system
%
%Input parameters
% x: Matching filter output
% M: Oversampling factor or samples per Symbol
% dseta: PLL parameter. Damping factor 
% Bn: PLL parameter. Noise BandWidth
%
%Output parameters
% zI, zQ: Decimated output samples (one per symbol)
%

x = sqrt( xI.^2 + xQ.^2 ); 

%PLL constants
T=1/fs;  %sampling frequency

%Computing the P-I loop-filter constants; k1 and k2
wn=Bn*T/( dseta+1/(4*dseta) );       %natural frequency 
k1 = 4*dseta*wn/(1+2*dseta*wn+wn^2); %k1
k2 = 4*wn^2/(1+2*dseta*wn+wn^2);     %k2

% clock recovery algorithm
lside=50;
tnow=lside*M+1;      % initialize variables
tau=0;
Lf=length(tnow:M:length(x)-lside);
xs=zeros(1,Lf);  
zI=zeros(1,Lf);  
zQ=zeros(1,Lf);  
vector_tau=zeros(size(x)); vector_tau(1)=tau; %for plotting
delta=0.1;                          % time for derivative
delta=round(M/8);                          % time for derivative

q1=0;
q2=0;

i=0;   %loop index
while tnow<length(x)-lside         % run iteration
    i=i+1;
    %TED
    xs(i)    = interpsinc(x,tnow+tau,lside);       % interp value at tnow+tau
    zI(i)    = interpsinc(xI,tnow+tau,lside);
    zQ(i)    = interpsinc(xQ,tnow+tau,lside);
    x_deltap = interpsinc(x,tnow+tau+delta, lside);% value to right
    x_deltam = interpsinc(x,tnow+tau-delta,lside); % value to left
    dx       = x_deltap-x_deltam;                  % numerical derivative
    
    
    e=dx; %*xs(i);
    % Lazo
    u=k2*e+q1;
    v=k1*e+u;
    w=v+q2;
    q1=u;           % Actualizacion variables de estado para el siguiente i
    q2=w;
    tau=q2;
    
    
    tnow=tnow+M; 
    vector_tau(i)=tau;      % save for plotting
end

% plot results
subplot(2,2,1), plot(xI, xQ,'.')        % plot constellation diagram
title('Reloj de baudio. Entrada'); axis equal; grid
xlabel('I'); ylabel('Q');
vv=axis();
subplot(2,2,2), plot(zI, zQ,'.')        % plot constellation diagram
title('Salida'); axis equal; grid;
xlabel('I'); ylabel('Q');
axis(vv);
subplot(2,1,2), plot(vector_tau(1:i-2))        % plot trajectory of tau
ylabel('Fase de muestreo'); xlabel('muestras'); grid
sgtitle('Sincronismo de tiempo. Reloj de baudio.')
