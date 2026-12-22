classdef dp_node_identify_sequences < dp_node

    % searches for files according to pattern in input.ip
    %
    % pattern is given as { {field_name, this_pattern} } where
    % this_pattern is an expression going into 'dir'

    % xxx: improvements needed, errors here leads to a drop of the 
    %      subject in the reporting, check this

    properties
        patterns;
        multiple_hit_strategy = 'error'; % alt: first, last
    end

    methods 

        function obj = dp_node_identify_sequences(varargin)

            if (numel(varargin) == 1)
                patterns = varargin{1};
            elseif (numel(varargin) == 2)
                patterns = cell(1,1);
                for c = 1:2:numel(varargin)
                    patterns{c}{1} = varargin{c};
                    patterns{c}{2} = varargin{c+1};
                end
            else
                error('need a pair: field name + id string')
            end


            if (~iscell(patterns)) || (~iscell(patterns{1}))
                error('expected input: {{field_name, pattern}_i}'); 
            end

            obj.patterns = patterns;

            obj.get_dpm('execute').do_run = 0;

            obj.input_spec.remove('op');
            
        end

        function d = cached_dir(obj, pattern, refresh)
        
            persistent cache

            if isempty(cache)
                cache = containers.Map('KeyType', 'char', 'ValueType', 'any');
            end

            if nargin < 3 || isempty(refresh)
                refresh = false;
            end

            key = char(pattern);

            if refresh || ~isKey(cache, key)

                d = dir(pattern);
                cache(key) = d;

                % Estimate the size of the cached results and keys
                cachedValues = values(cache); %#ok<NASGU>
                cachedKeys = keys(cache);                %#ok<NASGU>
                valueInfo = whos('cachedValues');
                keyInfo = whos('cachedKeys');
                cacheBytes = valueInfo.bytes + keyInfo.bytes;

                limitBytes = 100 * 1024^2;
                if cacheBytes >= limitBytes
                    warning('cachedDir:CacheOver100MB', ...
                        'cachedDir cache is approximately %.1f MiB.', ...
                        cacheBytes / 1024^2);
                end
            else
                d = cache(key);
            end
        end

        function output = i2o(obj, input)

            % make a pass-through to keep all info
            output = input;

            % Correction of stupid mistake
            if (isfield(input, 'nii_path'))
                input.ip = input.nii_path;
            end

            % grab all files and remove files starting with '.'
            d = obj.cached_dir(fullfile(input.ip, '*.*'));

            if (numel(d) == 0) && (~isfolder(input.ip))
                error('input path does not exist (%s) in node %s', input.ip, obj.name);
            end

            ind = cellfun(@(x) x(1) == '.', {d.name});
            d = d(~ind);

            % Match files to patterns
            f = obj.patterns;

            function files = pattern2files(pattern)
                
                if (iscell(pattern))
                    files = {};
                    for c_file = 1:numel(pattern)
                        files = cat(2, files, pattern2files(pattern{c_file}));
                    end
                    return;
                end

                listing = {d.name};
                expr = ['^' regexptranslate('wildcard', pattern) '$'];
                try
                    hit = ~cellfun('isempty', regexp(listing, expr, 'once'));
                catch me
                    1;
                end
                files = listing(hit);
            end

            files = cell(1, numel(f));
            for c = 1:numel(f)
                files{c} = pattern2files(f{c}{2});
            end

            % Assign where we had exactly one match
            for c = 1:numel(f)
                if (numel(files{c}) == 1) %#ok<ISCL>
                    output.(f{c}{1}) = fullfile(input.ip, files{c}{1});
                end
            end

            % When having multiple files, follow the multiple hit strategy
            multiple_hit_error_unresolved = 0;
            for c = 1:numel(f)
                if (numel(files{c}) > 1)

                    switch (obj.multiple_hit_strategy)

                        case 'first'
                            tmp = files{c}{1};
                        case 'last'
                            tmp = files{c}{end};
                        case 'second'
                            tmp = files{c}{2};
                        case 'second_last'
                            tmp = files{c}{end-1};
                        otherwise
                            multiple_hit_error_unresolved = 1;
                            tmp = []; 
                    end

                    if (~isempty(tmp))
                        output.(f{c}{1}) = fullfile(input.ip, tmp); 
                    end
                end
            end

            
            % Report helpful information if output is unassigned
            all_found = 1;
            for c = 1:numel(f)

                if isfield(output, f{c}{1}) && ~isempty(output.(f{c}{1}))
                    continue;
                end

                all_found = 0;

                % General info
                obj.log(1, '\n%s: No file for field %s matching pattern %s', ...
                    input.id, f{c}{1}, formattedDisplayText(f{c}{2}));

                obj.log(1, '%s:   Was searching in: %s', input.id, input.ip);

                % Help user: List files
                ext = f{c}{2};
                ext = cat(2, '*', ext(find(ext == '.', 1, 'first'):end));

                d2 = pattern2files(ext);

                if (numel(d2) > 0)
                    obj.log(1, '%s:   Listing %s files in %s', input.id, ext, input.ip);

                    for c2 = 1:numel(d2)
                        obj.log(1, '%s:     %s', input.id, d2{c2});
                    end
                else
                    obj.log(1, '%s:   No %s files found in %s', input.id, ext, input.ip);
                end

            end

            % Final error management
            if (~all_found)

                switch (obj.multiple_hit_strategy)
                    case 'error'
                        if (multiple_hit_error_unresolved)
                            error('Multiple hit error unresolved');
                        end
                end

                error('All files not found');                

            end
            
        end

    end

end



