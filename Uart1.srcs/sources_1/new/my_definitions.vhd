-- ============================================================================
--     my_definitions                                                     
--     Container for custom definitions                                                        
-- ============================================================================
--  Engineer  : Chris C.              2026-11-29
-- ----------------------------------------------------------------------------



library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package cust_type_pkg is
	-- FSM States
	type state is (				
		IDLE,
		START,
		DATA,
		PARITY,
		STOP
	);
	-- Custom types for limiting parity and oversampling
	type parity_t is (		
		ODD,
		EVEN,
		MARK,
		SPACE,
		NONE
	);
	
	type oversample_t is (
	   x16,
	   x8
	);
end package cust_type_pkg;

package oversample_pkg is
    type oversample_t is (x8, x16);
	function to_real(o : oversample_t) return real;
end package oversample_pkg;

package body oversample_pkg is
	function to_real(o : oversample_t) return real is
    begin
        case o is
            when X8  => return 8.0;
            when X16 => return 16.0;
        end case;
    end function;
end package body oversample_pkg;
