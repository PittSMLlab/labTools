function data = getDataEMGtraces(expData,muscle,cond,leg,late,strides, ...
    IgnoreStridesEarly,IgnoreStridesLate)
%GETDATAEMGTRACES Get aligned EMG traces of one muscle and leg.
%
%   Returns the processed EMG of one muscle, aligned to the gait cycle on
% the events RHS, LTO, LHS, RTO (left leg: LHS, RTO, RHS, LTO) with
% alignment lengths of 16, 32, 16, and 32 samples, for the last or first
% strides of a condition. IgnoreStridesLate or IgnoreStridesEarly strides
% at that end of the condition are skipped first.
%
% Side effects: warns when the condition has fewer strides than requested
%   from its start (and returns the strides available); errors for an
%   invalid leg, an invalid late, or too few strides from the end.
%
% Inputs:
%   expData            - experimentData to read from
%   muscle             - muscle name without side prefix, e.g., 'TA'
%   cond               - cell array with the condition name
%   leg                - 'R' or 'L'
%   late               - 1 for the last strides, 0 for the first strides
%   strides            - number of strides to return
%   IgnoreStridesEarly - (optional) number of initial strides to skip;
%                        used when late is 0 (default: 0)
%   IgnoreStridesLate  - (optional) number of final strides to skip;
%                        used when late is 1 (default: 0)
%
% Outputs:
%   data - alignedTimeSeries of the selected strides
%
% Toolbox Dependencies: None
%
% EXAMPLE:
%   data = getDataEMGtraces(expData,'TA',{'TM base'},'R',1,40,[],5);
%   returns the last 40 strides of the right TA during treadmill baseline,
%   excluding the final 5.
%
% See also PLOTEMGTRACES.

%% Populate defaults
if nargin < 7 || isempty(IgnoreStridesEarly)
    % default ignore 0
    IgnoreStridesEarly = 0;
end

if nargin < 8 || isempty(IgnoreStridesLate)
    % default ignore 0
    IgnoreStridesLate = 0;
end

%% Align the EMG
alignmentLengths = [16,32,16,32];
% events={'kinRHS','kinLTO','kinLHS','kinRTO'};
events = {'RHS','LTO','LHS','RTO'};
leftOrder = [3,4,1,2];  % left leg starts the cycle at LHS
if leg == 'R'
    data = expData.getAlignedField('procEMGData',cond,events, ...
        alignmentLengths).getPartialDataAsATS({['R' muscle]});
elseif leg == 'L'
    data = expData.getAlignedField('procEMGData',cond, ...
        events(leftOrder),alignmentLengths).getPartialDataAsATS( ...
        {['L' muscle]});
else
    error('leg input is either L or R')
end

%% Select the strides
% MATLAB indexing is inclusive: the last 5 of 10 strides are 6:10.
nStrides = size(data.Data,3);
if late == 1
    if nStrides >= strides + IgnoreStridesLate
        % e.g., if IgnoreStridesLate = 5, strides = 40, we should go for
        % [length-44:length-5]
        lastStride = nStrides - IgnoreStridesLate;
        data = data.getPartialStridesAsATS( ...
            lastStride-strides+1:lastStride);
    else
        error(['The are less strides than expected. Check why this ' ...
            'might be the case.']);
    end
elseif late == 0
    if nStrides >= strides + IgnoreStridesEarly
        % given IgnoreStridesEarly = 5, strides = 10, will get [6:15],
        % which are 10 strides
        data = data.getPartialStridesAsATS( ...
            IgnoreStridesEarly+1:strides+IgnoreStridesEarly);
    else
        % if requesting early but not enough strides are in the data,
        % get from the requested start to the end of the array.
        data = data.getPartialStridesAsATS( ...
            IgnoreStridesEarly+1:nStrides);
        warning([cond{1} ' does not have ' num2str(strides) ...
            ' strides, will get from stride [' ...
            num2str(IgnoreStridesEarly+1) ' to ' num2str(nStrides) ...
            '], which is the end of the array']);
    end
else
    error('Input the type of data that you want late=1')
end

end
