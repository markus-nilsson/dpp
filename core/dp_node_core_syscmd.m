classdef dp_node_core_syscmd < dp_node_core_log & handle

    properties (Hidden)
        conda_env = '';
        sys_cmd_timeout = -1; % -1: do not apply
    end

    methods

        function obj = dp_node_core_syscmd()

            % test if the conda environment exists
            if (~isempty(obj.conda_env))
                1;
            end

        end

        function [status, result, cmd_full] = syscmd(obj, cmd)

            if (ismac)

                [status, result, cmd_full] = obj.mac_cmd(cmd);

            elseif (isunix)

                [status, result, cmd_full] = obj.linux_cmd(cmd);

            else % assume windows

                [status, result, cmd_full] = obj.win_cmd(cmd);

            end

            % xxx: turn off the error if the node wants to deal with 
            %      this itself
            if (status ~= 0)
                error(result); 
            end

            obj.log(2, result);

        end



    end

    methods (Hidden)

        % linux call, use conda if asked for
        function [status, result, cmd] = linux_cmd(obj, cmd)

            if (~isempty(obj.conda_env))

                cmd = cat(2, sprintf('conda run -n %s ', obj.conda_env), ...
                    sprintf('--cwd %s ', pwd), cmd);

            end

            cmd_full = [getenv('SHELL') ' --login -c '' ' cmd ' '' '];

            [status, result] = system(cmd_full);

        end
        
        % windows call
        % may be improved to use linux subsystem when called for
        function [status, result, cmd] = win_cmd(obj, cmd)
            [status, result] = system(cmd);
        end

        % mac call
        function [status, result, cmd] = mac_cmd(obj, cmd)

            if (~isempty(obj.conda_env))

                cmd = cat(2, sprintf('conda run -n %s ', obj.conda_env), ...
                    sprintf('--cwd %s ', pwd), cmd);

            end


            cmd_full = [getenv('SHELL') ' --login -c '' ' cmd ' '' '];

            if (obj.sys_cmd_timeout < 0)
                [status, result] = system(cmd_full);
            else
                [status, result, timed_out] = dp_node_core_syscmd.system_timeout(...
                    cmd, obj.sys_cmd_timeout);

                if (timed_out)
                    obj.log(0, 'Error: Operation times out');
                    error('operation timed out');
                end
            end
                    
        end

    end

    methods (Static)

        function [status, result, timed_out] = system_timeout(cmd, t_timeout)

            shell = getenv('SHELL');

            % Unique marker file
            timeout_file = [tempname '.timeout'];

            % Escape command for inclusion inside single quotes
            cmd = strrep(cmd, '''', '''"''"''');

            cmd_full = sprintf([ ...
                '%s --login -c ''', ...
                '%s & ', ...
                'pid=$!; ', ...
                ...
                '(sleep %.6g; ', ...
                'if kill -0 $pid 2>/dev/null; then ', ...
                ...
                'touch "%s"; ', ...
                ...
                'desc=""; ', ...
                'new="$pid"; ', ...
                'while [ -n "$new" ]; do ', ...
                'next=""; ', ...
                'for p in $new; do ', ...
                'children=$(pgrep -P $p 2>/dev/null); ', ...
                'next="$next $children"; ', ...
                'done; ', ...
                'desc="$next $desc"; ', ...
                'new="$next"; ', ...
                'done; ', ...
                ...
                'kill -KILL $desc 2>/dev/null; ', ...
                'kill -KILL $pid 2>/dev/null; ', ...
                'fi', ...
                ') & watchdog=$!; ', ...
                ...
                'wait $pid; exitcode=$?; ', ...
                'kill $watchdog 2>/dev/null; ', ...
                'wait $watchdog 2>/dev/null; ', ...
                'exit $exitcode'''], ...
                shell, cmd, t_timeout, timeout_file);

            [status, result] = system(cmd_full);

            % Did the watchdog trigger?
            timed_out = isfile(timeout_file);

            % Clean up marker
            if timed_out
                delete(timeout_file);
            end
        end

    end

end