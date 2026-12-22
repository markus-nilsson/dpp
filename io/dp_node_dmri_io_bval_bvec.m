classdef dp_node_dmri_io_bval_bvec < dp_node

    % Builds an input structure suitable for dmri operations
    % with outputs as follows
    %
    % dmri_fn
    % bval_fn
    % bvec_fn

    properties
        dmri_field_name
    end
    
    methods

        function obj = dp_node_dmri_io_bval_bvec(dmri_field_name)
            if (nargin < 1), dmri_field_name = 'dmri_fn'; end
            obj.dmri_field_name = dmri_field_name;
        end
            

        function output = i2o(obj, input)

            [a,b] = mdm_fn_nii2bvalbvec(input.(obj.dmri_field_name));

            output = input;
            output.dmri_fn = input.(obj.dmri_field_name); 
            output.bval_fn = a;
            output.bvec_fn = b;
            
        end

        function output = execute(obj, input, output)

            try
                q = mdm_txt_read(output.bvec_fn);
                if (numel(q) == 1) && all(q{1} == '0 0 0')
                    msf_delete(output.bval_fn);
                    msf_delete(output.bvec_fn);
                    1;
                end
            catch
            end

            % Never overwrite here
            if isfile(output.bval_fn) && isfile(output.bvec_fn)
                return;
            end

            if isfile(output.bval_fn) || isfile(output.bvec_fn)
                error('bval or bvec missing, not both, strange case, abort');
            end

            % Grab dMRI header
            h = mdm_nii_read_header(input.dmri_fn);

            % bval and bvec missing, try something
            if (isfield(input, 'json_fn'))
                json = readdictionary(input.json_fn);

                % Could it be a b0 file?
                sequence_name = json("SequenceName");
                if (contains(sequence_name{1}, 'b0')) && (h.dim(5) == 1)
                    
                    msf_mkdir(fileparts(output.bval_fn));
                    mdm_txt_write({'0'}, output.bval_fn);
                    mdm_txt_write({'0', '0', '0'}, output.bvec_fn);

                end

            end
            1;
        end
    end   

end