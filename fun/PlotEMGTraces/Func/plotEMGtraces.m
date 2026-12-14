function [fh, dataPlotted] = plotEMGtraces(expData,conds,muscle,late, ...
    strides,normalize,normCond,IgnoreStridesEarly,IgnoreStridesLate, ...
    normConStride,normCondLate,normCondIgnoreEarly,normCondIgnoreLate, ...
    fh,ph,dataPlotted)
%PLOTEMGTRACES Plot EMG traces of several conditions for each muscle.
%
%   Draws, for each condition, muscle, and leg, the average of the
% requested strides with a 16-84 percentile band (written for the Nimbus
% generalization project). By default it opens a new figure with one
% subplot per muscle and leg (5 x 6 grid, room for all 28 sensors); pass
% fh and ph to draw into existing axes instead. Optionally scales each
% trace between the minimum and maximum of the average normCond trace
% (by default the last 40 strides of normCond, excluding its final 5).
% Also returns the plotted (normalized) stride data so callers can run
% statistics on exactly what was drawn.
%
% Side effects: opens a figure unless fh is given; draws into the
%   subplots or ph; errors if normalize is 1 and normCond is empty.
%
% Inputs:
%   expData             - experimentData to read from
%   conds               - cell array of condition names, e.g.,
%                         {'TM base'}
%   muscle              - cell array of muscle names without side prefix
%   late                - per condition, 1 for the last strides, 0 for
%                         the first
%   strides             - per condition, number of strides to average
%   normalize           - (optional) 1 to normalize the traces
%                         (default: 0)
%   normCond            - condition used for normalization; required
%                         when normalize is 1
%   IgnoreStridesEarly  - (optional) per condition, initial strides to
%                         skip when late is 0 (default: none)
%   IgnoreStridesLate   - (optional) per condition, final strides to
%                         skip when late is 1 (default: none)
%   normConStride       - (optional) number of normCond strides to
%                         average for normalization (default: 40)
%   normCondLate        - (optional) 1 to take the normCond strides from
%                         the end, 0 from the start (default: 1)
%   normCondIgnoreEarly - (optional) initial normCond strides to skip
%                         (default: [])
%   normCondIgnoreLate  - (optional) final normCond strides to skip
%                         (default: 5)
%   fh                  - (optional) figure to draw into (default: new
%                         figure)
%   ph                  - (optional) numel(conds) x 2 array of axes;
%                         ph(c,1) gets the right leg and ph(c,2) the
%                         left leg of condition c. Indexed by condition
%                         only, so with several muscles every muscle
%                         draws into the same axes (default: 5 x 6
%                         subplot grid)
%   dataPlotted         - (optional) cell array from an earlier call to
%                         fill further (default: new
%                         numel(muscle) x numel(conds) x 2 cell)
%
% Outputs:
%   fh          - figure handle
%   dataPlotted - numel(muscle) x numel(conds) x 2 cell; dataPlotted{m,
%                 c,l} holds the Data (samples x 1 x strides) of muscle
%                 m, condition c, and leg l (1 = R, 2 = L), after
%                 normalization when normalize is 1
%
% Toolbox Dependencies: Statistics and Machine Learning Toolbox (through
%   alignedTimeSeries.plot)
%
% Example:
%   fh = plotEMGtraces(expData,{'TM base'},{'TA'},1,40);
%   plots the average of the last 40 strides of TA during treadmill
%   baseline.
%
%   [fh,dataPlotted] = plotEMGtraces(expData,{'Adap','Post'},{'TA'}, ...
%       [1 1],[40 40],1,{'TM base'},[0 0],[5 5],[],[],[],[],fh,ph);
%   plots the last 40 strides of Adap and of Post, each skipping its
%   final 5, normalized to baseline, into the 2 x 2 axes ph of figure
%   fh.
%
% See also GETDATAEMGTRACES, EMG_TRACES_EXAMPLE.

%% Set default parameters
if nargin < 6 || isempty(normalize)
    normalize = 0;
end

if normalize == 1 && isempty(normCond)
    error(['You need to define which conditions to use for ' ...
        'normalization'])
end

% Default: skip no strides. Numeric (not cell) per condition, because
% getDataEMGtraces adds these counts to stride indices.
if nargin < 8 || isempty(IgnoreStridesEarly)
    IgnoreStridesEarly = zeros(1,numel(conds));
end

if nargin < 9 || isempty(IgnoreStridesLate)
    IgnoreStridesLate = zeros(1,numel(conds));
end

% norm cond, default get last 40 preceeding the very last 5.
if nargin < 10 || isempty(normConStride)
    normConStride = 40;
end
if nargin < 11 || isempty(normCondLate)
    normCondLate = 1;
end
if nargin < 12 || isempty(normCondIgnoreEarly)
    normCondIgnoreEarly = [];
end
if nargin < 13 || isempty(normCondIgnoreLate)
    normCondIgnoreLate = 5;
end

if nargin < 14 || isempty(fh)
    fh = figure('Units','Normalized');
end
% ph will be set later, see code below for phCur
if nargin < 15
    ph = [];
end

if nargin < 16 || isempty(dataPlotted)
    % initialize return val, muscle x cond x 2 legs
    dataPlotted = cell(length(muscle),numel(conds),2);
end % if provided will simply populate it and return again.

%% Plot config
% Default 5x6 layout, which can fit all muscles (max 28 sensors
% available)
row   = 5;
colum = 6;
prc   = [16,84];  % percentile band: mean +/- 1 SD for normal data
% NOTE: inherited value; individual strides are not drawn because
% individualLineStyle is 0.
plottedInds = -49:0;

lm = 1:2:2*length(muscle)+1;
poster_colors;
colorOrder = [p_red; p_orange; p_fade_green; p_fade_blue; p_plum; ...
    p_green; p_blue; p_fade_red; p_lime; p_yellow; [0 0 0]];
condColors = colorOrder;
if length(conds) > length(colorOrder)
    condColors = [colorOrder; rand(1)*colorOrder];
end

set(fh,'Color','w')
hold on

%% Plot each muscle, leg, and condition
leg = {'R','L'};
for mscl = 1:length(muscle)
    for side = 1:2
        for con = 1:length(conds)
            data = getDataEMGtraces(expData,muscle{mscl},conds(con), ...
                leg{side},late(con),strides(con), ...
                IgnoreStridesEarly(con),IgnoreStridesLate(con));
            if normalize == 1
                % baseline always get last 40 excluding the last 5
                norm = getDataEMGtraces(expData,muscle{mscl},normCond, ...
                    leg{side},normCondLate,normConStride, ...
                    normCondIgnoreEarly,normCondIgnoreLate);
            end
            tit = [leg{side} muscle{mscl}];

            if normalize == 1
                % norm=nanmax(nanmean(squeeze(norm.Data)));
                % data.Data=bsxfun(@rdivide,data.Data,norm);
                normMean = mean(squeeze(norm.Data),2,'omitnan');
                normM    = max(normMean,[],'omitnan');
                normm    = min(normMean,[],'omitnan');
                % normM=nanmax(squeeze(norm.Data),[],'all');
                % normm=nanmin(squeeze(norm.Data),[],'all');
                data.Data = (data.Data-normm)/(normM-normm);
            end

            if isempty(ph)
                phCur = subplot(row,colum,lm(mscl)+side-1);
            else
                phCur = ph(con,side);
            end
            data.plot(fh,phCur,condColors(con,:),[],0,plottedInds, ...
                prc,false);
            if late(con) == 1
                condlegend(con) = strcat(repmat(conds(con),1,1), ...
                    '_{late}');
            else
                condlegend(con) = strcat(repmat(conds(con),1,1), ...
                    '_{early}');
            end

            dataPlotted{mscl,con,side} = data.Data;
        end
        axis tight
        ylabel('')
        ylabel(tit)
        grid on
        ll = findobj(phCur,'Type','Line');
    end
end
% if late==1
%     title('Late Phases')
%
% else
%     title('Early Phases')
% end
legend(ll(end:-1:1),condlegend{:})

end
