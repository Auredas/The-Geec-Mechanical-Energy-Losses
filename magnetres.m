% This code is a further development of the code created by Luisa Fortes,
% as part of her thesis looking into mechanical losses. The code was also
% updated to an octave version from a Matlab version.

% === LOAD DATA (no header row) ===
filename = '2.5.csv';
Data = csvread(filename);

Time_Column = Data(:,1);
Magnet_Column = Data(:,2);

% === FILTER SETTINGS ===
Filter_Order = 10;           % moderate filter order to remove small noise
Filter_Cutoff = 0.1;         % keeps main peaks intact
b = fir1(Filter_Order, Filter_Cutoff);
Filtered_Magnet_Column = filtfilt(b, 1, Magnet_Column);

% === SHIFT FILTERED DATA FOR VISUAL CLARITY ===
Shift_Value = abs(min(Filtered_Magnet_Column)) + 20;
Shifted_Filtered_Data = Filtered_Magnet_Column + Shift_Value;

% === PEAK DETECTION USING ADAPTIVE THRESHOLD ===
signal_std = std(Shifted_Filtered_Data);
MinPeakHeight = mean(Shifted_Filtered_Data) + 0.3*signal_std;
MinPeakDistance = round(0.25 / mean(diff(Time_Column)));  % in samples

[pks, locs] = findpeaks(Shifted_Filtered_Data, ...
    'MinPeakHeight', MinPeakHeight, ...
    'MinPeakDistance', MinPeakDistance);

locs_time = Time_Column(locs);  % convert indices to time

% === CALCULATE WHEEL ROTATIONAL SPEED IN RPM ===
delta_t = diff(locs_time);           % seconds between consecutive peaks
wheel_rpm = 60 ./ delta_t;           % convert to revolutions per minute
speed_time = locs_time(1:end-1) + delta_t/2;  % assign speed to midpoints

% === CALCULATE DECELERATION ===
rpm_slope = diff(wheel_rpm) ./ diff(speed_time);        % slope in RPM/s

% Maximum and average deceleration (negative slopes only)
max_decel = min(rpm_slope);                  % most negative slope
avg_decel = mean(rpm_slope(rpm_slope < 0));  % average deceleration

% === PLOT RESULTS IN SUBPLOTS ===
figure('position', [100, 100, 1600, 800]);

% --- Top plot: magnetic signal with peaks ---
subplot(2,1,1);
hold on; grid on;
plot(Time_Column, Magnet_Column, 'b', 'LineWidth', 1.2);
plot(Time_Column, Shifted_Filtered_Data, 'g', 'LineWidth', 1.5);
plot(locs_time, pks, 'ro', 'MarkerFaceColor', 'r', 'MarkerSize', 6);
xlabel('Time (s)');
ylabel('Magnetic Field (shifted, μT)');
title('Magnetic Wheel Sensor Data - Peak Detection');
legend('Raw Data', 'Filtered (Shifted) Data', 'Detected Peaks');

% --- Bottom plot: wheel RPM with markers ---
subplot(2,1,2);
hold on; grid on;
plot(speed_time, wheel_rpm, 'm-o', 'LineWidth', 1.5, 'MarkerFaceColor','m');  % RPM with markers
xlabel('Time (s)');
ylabel('Wheel Speed (RPM)');
title(sprintf('Wheel RPM - Max Decel: %.2f RPM/s, Avg Decel: %.2f RPM/s', max_decel, avg_decel));
legend('Wheel RPM');

