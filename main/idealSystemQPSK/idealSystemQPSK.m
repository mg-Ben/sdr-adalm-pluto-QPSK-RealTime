%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%
% Design of Communication Systems and Equipment
% file: BasicQPSKwithAllSynchronizations.m
%
% System with QPSK modulation and that includes the following files: 
%   - PLL timing synchronization: timingRecoveryQPSK.m
%   - PLL derotation and slicer: derotationQPSK.m
%   - Disambiguation: disambiguationQPSK.m
%   - input data. txStream.mat
%   - msg2text. ascii code to text 
%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%%

addpath(genpath("functions"));
clear all; close all; clc;

% -------------------------------------------------------------------------
% -                     INPUT GLOBAL VARIABLES                            -
% -------------------------------------------------------------------------
%% Common variables
test_mode                                                       = 1;        % Decides whether send signals over the air or not (test mode)
plot_signals                                                    = 1;        % Decides whether we want to plot signals or not
M                                                               = 9;        % Oversamplig factor
fs                                                              = 10000;    % Sampling frequency (after oversampling)
fc                                                              = 2000;     % Carrier frequency
automatic_beginning_detection                                   = 1;        % Decides whether we want to use an algorithm for automatic detection of beginning for xfI and xfQ or not
automatic_beginning_detecion_correlation_tolerance              = 0.0005;   % When detecting where to take x signal from 20K received y signal, we use cross correlation and detect the maximum with a tolerance such that correlation >= maximum - tolerance
normalize_rms                                                   = 0;        % Decides whether we want to normalize R.M.S. for xfI and xfQ
agc                                                             = 0;        % Decides whether we want to use AGC or not
agc_mu                                                          = 0.05;     % Automatic Gain Control mu parameter (only in AGC mode on)
%% Tx settings
syncHeader_zeroMean = 0;    % 0: False. 1: True (decides whether user wants to use synchronization Header for zero-mean signal); only works when we don't randomize bits
randomize_bits      = 1;    % 0: False. 1: True
Tt                  = 20;   % Transmission duration (s): only for non test mode
%% Channel settings (only for TEST mode)
SNR                 = 30;    %dB (e.g. 30)
%% Rx settings
Ny                  = 20000;
frameHeader         = [1 0 1 0 0 1 1 1 0 1]; % frame Sychronization (included in txStream file)
%% Other settings
% ps = hamming(M); % Shaping filter and Matching filter pulse shape
beta = 0.5;
toffset = 0;
l = (M-1)/(2*M);
ps = srrc(l, beta, M, toffset); % Final length of pulse-shape is 2*l*M +1. We adjust l such that final length is M
%% Settings for TEST Mode:
phi                 = 0;     % Carrier phase error (e.g. pi/8)
deltafc             = 10;     % Carrier frequency error (e.g. 10)


% -------------------------------------------------------------------------
% -                               MAIN                                    -
% -------------------------------------------------------------------------
Ts =1/fs;

if randomize_bits == 1 && syncHeader_zeroMean == 1
    disp('Se ha elegido la opción de utilizar la cabecera de sincronización especial para anular la media de la señal transmitida y, al mismo tiempo, se ha configurado la opción de aleatorizar los bits.')
    disp('Dado que la cabecera de sincronización implementada depende de los bits transmitidos y es solamente válida para los bits sin aleatorizar, se ha reconfigurado el código para utilizar la cabecera por defecto.')
    syncHeader_zeroMean = 0;
end

%%  Define the transmitted bits as [synchronizationHeader + disambiguationHeader + txStream + zeros]
% Synchronization Header necessary for time synchronization:
synchroHeader= zeros(1,500);
switch syncHeader_zeroMean
    case 0 % Don't use especial synchronization Header for zero-mean
        synchroHeader=repmat([1 1 0 0 1 0 0 1], 1, 65);
    case 1 % Use especial synchronization Header for zero-mean
        % We define the synchronization Header by parts: I and Q,
        % because transmitted bits are different for each
        synchroHeader_I_zeroMean = repmat([1 1 1 1 1 -1], 1, 17);
        synchroHeader_Q_zeroMean = [repmat([1 1 1 -1], 1, 24), 1, 1, 1, 1, 1, 1];
        % Then, we define the global synchronization Header by
        % alternating bits:
        synchroHeader_zeroMean = zeros(1, length(synchroHeader_I_zeroMean)+length(synchroHeader_Q_zeroMean));
        synchroHeader_zeroMean(1:2:end) = synchroHeader_I_zeroMean;
        synchroHeader_zeroMean(2:2:end) = synchroHeader_Q_zeroMean;
        % Convert it from [-1, 1] to [0, 1] values:
        synchroHeader_zeroMean = (synchroHeader_zeroMean+1)/2;
        synchroHeader = synchroHeader_zeroMean;
end


% Disambiguation Header
rng(0); disambiguationHeader = round(rand(1,50)); % Remove the synchronization phase ambiguity


% txStream
load("others/resources/txStream.mat") % Loading the bits
original_payload = txStream;
% txStream consists of:
% [Heading bits (8 bits)]
% [frameHeader (10 bits)]
% [Number of message characters, in bytes (24 bits)]
% [Message]
% [Trailing bits (8 bits)]

% Randomize bits
if randomize_bits==1
    % Get the number of message characters (i.e. number of bytes):
    number_of_bytes_binary = txStream(19:19 + 24-1)';
    number_of_bytes_decimal = bin2dec(char(number_of_bytes_binary + '0'));
    % Create a random sequence of "number_of_bytes_decimal*8" bits:
    random_sequence = randi([0 1], number_of_bytes_decimal*8, 1);
    % XOR it with message in txStream:
    message = txStream(43:43 + number_of_bytes_decimal*8-1);
    xor_message = xor(random_sequence, message);
    txStream(43:43 + number_of_bytes_decimal*8-1) = xor_message;
end


% Final bits to transmit:
payload = txStream;
txStream = [synchroHeader'; disambiguationHeader'; txStream; zeros(100,1)]; %zeros are added                                                    %compensate the                                                      %filters

% (Optional): plot complete transmitted vector
if plot_signals == 1
    figure;
    Tb = Ts*M;
    t = (0:length(txStream)-1)*Tb;
    switch randomize_bits
        case 0
            stem(t, [synchroHeader, zeros(1, length(disambiguationHeader)), zeros(1, length(payload)), zeros(1,100)]);
            hold on;
            stem(t, [zeros(1, length(synchroHeader)), disambiguationHeader, zeros(1, length(payload)), zeros(1,100)]);
            legend('XOR bits');
            hold on;
            stem(t, [zeros(1, length(synchroHeader)), zeros(1, length(disambiguationHeader)), payload', zeros(1,100)])
            legend('Synchronization Header', 'Disambiguation Header', 'Payload');
            hold off;
        case 1
            subplot(3, 1, 1);
            stem(t, [synchroHeader, zeros(1, length(disambiguationHeader)), zeros(1, length(payload)), zeros(1,100)]);
            hold on;
            stem(t, [zeros(1, length(synchroHeader)), disambiguationHeader, zeros(1, length(payload)), zeros(1,100)]);
            hold on;
            stem(t, [zeros(1, length(synchroHeader)), zeros(1, length(disambiguationHeader)), original_payload', zeros(1,100)])
            legend('Synchronization Header', 'Disambiguation Header', 'Payload');
            subplot(3, 1, 2);
            stem(t, [zeros(1, length(synchroHeader)), zeros(1, length(disambiguationHeader)), zeros(1, 42), random_sequence', zeros(1, 8), zeros(1,100)])
            subplot(3, 1, 3);
            stem(t, [synchroHeader, zeros(1, length(disambiguationHeader)), zeros(1, length(payload)), zeros(1,100)]);
            hold on;
            stem(t, [zeros(1, length(synchroHeader)), disambiguationHeader, zeros(1, length(payload)), zeros(1,100)]);
            hold on;
            stem(t, [zeros(1, length(synchroHeader)), zeros(1, length(disambiguationHeader)), payload', zeros(1,100)])
            legend('Synchronization Header', 'Disambiguation Header', 'Payload');
            hold off;
    end
end

%% Signal processing: Baseband Tx - mapping + shaping filter
% QPSK mapping
mI = 2*txStream(1:2:end)-1;
mQ = 2*txStream(2:2:end)-1;
NSymbols = length(mI);   %Number of Symbols


%Shaping filtering - oversampling + pulse shaping
% Oversampling by M
meI=zeros(1, M*NSymbols);      
meI(1:M:end)= mI;        % Oversampling the message vector by M
meQ=zeros(1, M*NSymbols);      
meQ(1:M:end)= mQ;        % Oversampling the message vector by M


% Pulse shaping
msI=filter(ps,1,meI);              % convolve pulse shape with data
msQ=filter(ps,1,meQ);

% Plot FT of ps:
if plot_signals == 1
    [Ps_jw, f] = freqz(ps, 1, 8192, 'whole', fs);
    Ps_jw = fftshift(Ps_jw);
    f = f - fs/2;
    figure;
    subplot(211);
    plot(f, abs(Ps_jw));
    title('|P_s(j\omega)|');
    xlabel('f [Hz]');
    subplot(212);
    plot(f, angle(Ps_jw), 'r');
    title('Angle(P_s(j\omega))');
    xlabel('f [Hz]');
end

% Show mean of transmitted signals:
disp("Mean of I signal: " + mean(msI))
disp("Mean of Q signal: " + mean(msQ))


% (Optional): plot I and Q signals
if plot_signals == 1
    figure;
    t_symbols = (0:NSymbols-1)*Tb;
    t_samples = (0:length(msI)-1)*Ts;

    subplot(2, 3, 1);
    stem(t_symbols, mI)
    title('mI');
    subplot(2, 3, 2);
    stem(t_samples, meI)
    title('meI');
    subplot(2, 3, 3);
    stem(t_samples, msI)
    title('msI');
    subplot(2, 3, 4);
    stem(t_symbols, mQ)
    title('mQ');
    subplot(2, 3, 5);
    stem(t_samples, meQ)
    title('meQ');
    subplot(2, 3, 6);
    stem(t_samples, msQ)
    title('msQ');
end



%% Signal transmission and reception
switch test_mode
    case 0
        % TX:
        % ADALM-PLUTO initialization
        tx=sdrtx('Pluto');
        tx.CenterFrequency = fc;
        tx.Gain = -10;
        tx.BasebandSampleRate = fs;

        % Transmit signal over-the-air:
        x = msI' + 1j*msQ';
        if length(x) < 5000
            x = [x; zeros(5000-length(x),1)];
        end
        transmitRepeat(tx,x);
        pause(Tt)
        
        % RX:
        % ADALM-PLUTO initialization
        rx=sdrrx('Pluto');
        rx.CenterFrequency = fc;
        rx.BasebandSampleRate = fs;
        rx.GainSource = 'Manual';
        rx.Gain = 0;

        y=zeros(Ny,1);
        [y,valid,overflow]=rx();

        release(tx);
        release(rx);
    case 1
        % TX: Signal to transmit:
        x = msI' + 1j*msQ';
        if length(x) < 5000
            x = [x; zeros(5000-length(x),1)];
        end
        % We simulate that we transmit x 4 times:
        x = [x; x; x; x];
        % And, for rx side, we simulate that there is some random delay:
        random_delay = randi([1, 5000]);
        x   = [zeros(random_delay,1); x(1:end-random_delay)];

        k = (0:length(x)-1)';                         % sampling index = length(ms)
        c=exp( 1i*(2*pi*(fc+deltafc)*k*Ts+phi) );   % carrier at freq fc
        s=real( c.*x );     % modulation

        % CHANNEL - Adding noise
        Ps    = sum(s.^2)/length(s);    % Power of the  transmitted signal
        % Generate noise signal
        sigma = sqrt(Ps/(10^(SNR/10))); % Calculate the sigma of the noise
        % n = sqrt(1/2)*sigma*randn(size(s)) + 1i*sqrt(1/2)*sigma*randn(size(s));
        n = sigma*randn(size(s));
        r = s + n;                  % Received noisy signal

        % RX: Demodulation - modulation + filtering
        c2  = exp( -1j*(2*pi*fc*k*Ts) );     % synchronized cosine for mixing
        r2  = r.*c2;                         % demod received signal

        y = r2;
end

% (Optional): plot received signal
if plot_signals == 1
    figure;
    t = (0:length(y)-1)*Ts;
    subplot(2, 2, 1)
    stem(t, real(y)); title('Re\{y(t)\}')
    subplot(2, 2, 2)
    stem(real(y)); title('Re\{y[k]\}')
    subplot(2, 2, 3)
    stem(t, imag(y)); title('Im\{y(t)\}')
    subplot(2, 2, 4)
    stem(imag(y)); title('Im\{y[k]\}')
end

% Inside "y", we have several repetitions of the original vector (x).
% Decide from what index we will take the transmitted x vector inside y:
starting_index = 1;
switch automatic_beginning_detection
    case 0
        starting_index = input('Por favor, seleccione el índice a partir del cual (incluido) se desea tomar el vector recibido x: ');
    case 1
        % Algorithm to detect the beginning of xfI and xfQ on received buffer y:
        % We compute the cross-correlation with synchroHeader:
        % To do so, we can take the synchroHeader part of transmitted signal as:
        processed_synchroHeader_msI = msI(1:(length(synchroHeader)/2) * M)';
        processed_synchroHeader_msQ = msQ(1:(length(synchroHeader)/2) * M)';
        processed_synchroHeader = processed_synchroHeader_msI + 1j*processed_synchroHeader_msQ;
        % Cross correlation with y:
        [correlation, lags] = xcorr(y, processed_synchroHeader);
        [max_correlation, max_index] = max(real(correlation));
        max_indexes = find(real(correlation) >= max_correlation - automatic_beginning_detecion_correlation_tolerance);
        starting_index = lags(max_indexes(1))+1;

        if plot_signals == 1
            figure;
            subplot(311); stem(processed_synchroHeader_msI); hold on; stem(processed_synchroHeader_msQ); hold off; legend('Extracted synchroHeader from msI', 'Extracted synchroHeader from msQ');
            subplot(312); stem(real(y)); hold on; stem(imag(y)); hold off; legend('Re\{y\}', 'Im\{y\}')
            subplot(313);
            stem(lags, real(correlation));
            hold on;
            stem(lags(max_indexes), real(correlation(max_indexes)))
            yline(max_correlation - automatic_beginning_detecion_correlation_tolerance);
            hold off;
            legend('Re\{correlation\}', 'Maximum values', 'Max correlation - tolerance');
            title('Cross correlation between synchronization Header and received buffer y')
        end
end

transmitted_size = length(msI); % Here, we eliminate the added zeros that we added on tx side to fill 5000 samples
y_sample = y(starting_index:starting_index+transmitted_size-1);

% (Optional): implement AGC:
if agc == 1
    y_sample = AGC(y_sample, agc_mu, 0);
end

r2I = real(y_sample);
r2Q = imag(y_sample);

% (Optional): plot received signal
if plot_signals == 1
    figure;
    t = (0:length(y_sample)-1)*Ts;
    subplot(2, 2, 1)
    stem(t, r2I); title('r2I(t)')
    subplot(2, 2, 2)
    stem(r2I); title('r2I[k]')
    subplot(2, 2, 3)
    stem(t, r2Q); title('r2Q(t)')
    subplot(2, 2, 4)
    stem(r2Q); title('r2Q[k]')
end

% LPF:
order=30; fbe = [0 0.25 0.3 1]; damps=[1 1 0 0]; b = firpm(order,fbe,damps);
xfI = filter(b,1,r2I);
xfQ = filter(b,1,r2Q);

% (Optional): Normalize RMS:
if normalize_rms == 1
    rms_value = rms(xfI + 1j*xfQ);
    xfI = xfI/rms_value;
    xfQ = xfQ/rms_value;
end
disp("RMS of xfI + j*xfQ: " + rms(xfI + 1j*xfQ))

if plot_signals == 1
    figure;
    t = (0:length(xfI)-1)*Ts;
    subplot(2, 2, 1)
    stem(t, xfI); title('xfI(t) = LPF\{r2I(t)\}')
    subplot(2, 2, 2)
    stem(xfI); title('xfI[k] = LPF\{r2I[k]\}')
    subplot(2, 2, 3)
    stem(t, xfQ); title('xfQ(t) = LPF\{r2Q(t)\}')
    subplot(2, 2, 4)
    stem(xfQ); title('xfQ[k] = LPF\{r2Q[k]\}')
end

% Matching filtering
xI=filter(ps,1,xfI);
xQ=filter(ps,1,xfQ);
if plot_signals == 1
    figure;
    t = (0:length(xI)-1)*Ts;
    subplot(2, 2, 1)
    stem(t, xI); title('xI(t)')
    subplot(2, 2, 2)
    stem(xI); title('xI[k]')
    subplot(2, 2, 3)
    stem(t, xQ); title('xQ(t)')
    subplot(2, 2, 4)
    stem(xQ); title('xQ[k]')
end

% Timing Recovery
dseta = 4; Bn=1000;
figure;
[ztI, ztQ] = timingRecoveryPLLQPSK(xI, xQ, M, dseta,Bn,fs);

% Phase recovery and slicer
dseta2 = 1; Bn2 = 500;
figure;
[zI, zQ] = phaseRecoveryPLLQPSK(ztI, ztQ, dseta2,Bn2,fs);

% Phase Ambiguity Correction
rxStream = ambiguityCorrection(zI, zQ, disambiguationHeader);

%% Unframe and Message Visualization - frame synchronization + Presentation Layer
rh = xcorr(2*rxStream-1, 2*frameHeader-1); Rrh = rh( (length(rh)+1)/2:end );
[maxim, ind] = max(Rrh); headStart = ind(1);
if plot_signals == 1
    figure;
    subplot(411);
    stem(2*rxStream-1)
    title('Unframed stream');
    subplot(412);
    stem(2*frameHeader-1)
    title('Frame Header');
    subplot(413);
    stem(Rrh);
    title('Cross correlation between Unframed stream and Frame Header');
    subplot(414);
    stem(2*rxStream-1);
    hold on;
    found_header = NaN*zeros(length(rxStream), 1);
    found_header(ind:ind+length(frameHeader)-1) = rxStream(ind:ind+length(frameHeader)-1);
    stem(2*found_header-1);
    legend('Unframed stream', 'Located Frame Header')
    hold off;
end

% Presentation layer
lengthMessagebin = num2str( rxStream(headStart+10:headStart+10+(24-1)) );
lengthMessage    = bin2dec(lengthMessagebin(:)');
%lengthMessage=44;

rxMsg = rxStream(headStart+10+24:headStart+10+24+8*(lengthMessage)-1 );
if randomize_bits == 1
    rxMsg = xor(random_sequence', rxMsg);
end
disp(msg2text(rxMsg')); %ascii to text

% % timing recovery
% dseta = 1; Bn=25;
% [ztI, ztQ] = timingRecoveryQPSK(xI, xQ, M,dseta,Bn);
% % ztI = xI(30:M:end);   %counting the delays
% % ztQ = xQ(30:M:end);
% 
% % non-definitive code
% % zI  = zeros( size(ztI) ); zI(ztI>0) = 1;
% % zQ  = zeros( size(ztQ) ); zQ(ztQ>0) = 1;
% % rxStream=zeros( 1,2*length(zI) ); 
% % rxStream(1:2:end) = zI;
% % rxStream(2:2:end) = zQ;
% 
% % Phase recovery and slicer
% [zI, zQ] = derotationQPSK(ztI, ztQ);
% 
% % Phase ambiguity correction
% rxStream = disambiguationQPSK(zI, zQ, disambiguationHeader);
% 
% 
% %% Unframe and Message Visualization - frame synchronization + Presentation Layer
% disp('Frame Synchronization')
% rh = xcorr(2*rxStream-1, 2*frameHeader-1); Rrh = rh( (length(rh)+1)/2:end );
% [maxim, ind] = max(Rrh); headStart = ind(1); 
% if (maxim == 10) 
%   disp('  Sucessful Frame Header Detection');
% 
%   % Presentation layer
%   lengthMessagebin = num2str( rxStream(headStart+10:headStart+10+(24-1)) );
%   lengthMessage    = bin2dec(lengthMessagebin(:)');
%   %lengthMessage=44;
%   disp(['  Message length: ' num2str(lengthMessage)] );
% 
%   rxMsg = rxStream(headStart+10+24:headStart+10+24+8*(lengthMessage)-1 );
%   disp(['  Message: ' msg2text(rxMsg') ]); %ascii to text
% else
%    disp('  ERROR: Frame Header NOT Detected');  
% end;
