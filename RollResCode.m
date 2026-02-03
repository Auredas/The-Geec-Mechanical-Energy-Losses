clear; clc; close all;

wheel_radius_m = 0.203;     % Radius of the wheel in metres
g = 9.81;                  % Acceleration due to gravity (m/s^2)

do_plots = true;           % If true, a plot will be generated for each test file

min_rpm_for_fit = 20;       % Ignore very low RPM values
max_rpm_for_fit = 100;      % upper limit
trim_start_fraction = 0.2;  % Remove first 20% of coast data
trim_end_fraction   = 0.1;  % Remove last 10% of coast data

%%%%%% FIND FILES
files = dir('*.csv');      % Get a list of all CSV files in the current folder
if isempty(files)
    error('No CSV files found in this folder.'); % Stop if no data files exist
end

% Create a cell array to store results (rows = files, columns = result values)
results = cell(length(files)+1, 7);

% Header row describing each column
results(1,:) = {"file","n_peaks","alpha_rad_s2","a_m_s2","Crr","rpm_start","rpm_end"};

%%%%%% MAIN LOOP THROUGH FILES
for i = 1:length(files)
    filename = files(i).name;   % Get the name of the current CSV file

    % LOAD
    Data = dlmread(filename, ',');   % Read numeric data from CSV

    t = Data(:,1);        % First column = time (seconds)
    mag = Data(:,5);      % Fifth column = magnetic sensor signal

    % PEAK DETECTION
    dt_s = mean(diff(t)); % Average time between samples
    fs = 1/dt_s;          % Sampling frequency

    baseline_window_s = 0.6;
    baseline_N = max(3, round(baseline_window_s * fs));
    mag_detrended = mag - movmean(mag, baseline_N);
    mag_detect = abs(mag_detrended);

    signal_std = std(mag_detrended);
    MinPeakHeight = 0.7 * signal_std;

    min_peak_gap_s = 0.4;  % seconds
    MinPeakDistance = max(1, round(min_peak_gap_s / dt_s));

    % Detect peaks
    [pks_abs, locs] = findpeaks(mag_detect, ...
    'MinPeakHeight', MinPeakHeight, ...
    'MinPeakDistance', MinPeakDistance);

    % For plotting / reporting: get signed peak value from original signal
    pks = mag(locs);
    locs_time = t(locs);

    % RPM FROM PEAK SPACING
    dt = diff(locs_time);                 % Time between consecutive wheel revolutions
    rpm = 60 ./ dt;                       % Convert revolutions per second to RPM
    t_rpm = locs_time(1:end-1) + dt/2;    % Assign each RPM value to midpoint in time

    % CONVERT TO OMEGA
    omega = rpm * (2*pi/60);              % Convert RPM to angular speed (rad/s)

    % AUTO-SELECT COAST REGION
    mask = (rpm >= min_rpm_for_fit) & (rpm <= max_rpm_for_fit); % Logical filter

    t_fit = t_rpm(mask);        % Time values used for fitting
    omega_fit = omega(mask);    % Angular speed values used for fitting
    rpm_fit = rpm(mask);        % RPM values used for reporting

    % Trim start and end portions of data
    n = length(t_fit);
    i1 = max(1, round(1 + trim_start_fraction*n));
    i2 = min(n, round(n - trim_end_fraction*n));

    t_fit = t_fit(i1:i2);
    omega_fit = omega_fit(i1:i2);
    rpm_fit = rpm_fit(i1:i2);

    % LINEAR FIT
    p = polyfit(t_fit, omega_fit, 1); % Fit straight line omega = alpha*t + b
    alpha = p(1);                     % Slope = angular deceleration (rad/s^2)
    omega_hat = polyval(p, t_fit);

    % LINEAR DECEL + CRR
    a_lin = wheel_radius_m * alpha;   % Convert angular decel to linear decel
    Crr = abs(a_lin) / g;             % Rolling resistance coefficient

    % SAVE RESULTS
    results{i+1,1} = filename;
    results{i+1,2} = length(locs);
    results{i+1,3} = alpha;
    results{i+1,4} = a_lin;
    results{i+1,5} = Crr;
    results{i+1,6} = rpm_fit(1);
    results{i+1,7} = rpm_fit(end);

    % OPTIONAL PLOT
    if do_plots
        figure('name', filename);

        subplot(2,1,1); hold on; grid on;
        plot(t, mag, 'b');                                 % Raw magnetic signal
        plot(locs_time, pks, 'ro', 'markerfacecolor','r'); % Peaks on raw signal
        xlabel('Time (s)'); ylabel('Magnetic signal');
        title(['Peaks: ', filename]);

        subplot(2,1,2); hold on; grid on;
        plot(t_rpm, rpm, 'm-o');                           % Calculated RPM
        plot(t_fit, omega_fit * (60/(2*pi)), 'k.');        % Fit data in RPM
        plot(t_fit, omega_hat * (60/(2*pi)), 'k-', 'LineWidth',2); % Linear fit
        xlabel('Time (s)'); ylabel('RPM');
        title(sprintf('alpha=%.4f rad/s^2, a=%.4f m/s^2, Crr=%.5f', ...
            alpha, a_lin, Crr));
    end
end

%%%%%% EXPORT SUMMARY
outname = 'coastdown_summary.csv';
fid = fopen(outname, 'w');   % Open a new CSV file for writing

% Write column headers
fprintf(fid, 'file,n_peaks,alpha_rad_s2,a_m_s2,Crr,rpm_start,rpm_end\n');

for i = 2:size(results,1)
    if isempty(results{i,1}), continue; end % Skip empty rows

    % Write one line per test file
    fprintf(fid, '%s,%d,%.6f,%.6f,%.6f,%.2f,%.2f\n', ...
        results{i,1}, results{i,2}, results{i,3}, results{i,4}, ...
        results{i,5}, results{i,6}, results{i,7});
end

fclose(fid);   % Close the file
disp(['Done. Saved summary file: ', outname]);

