-- ============================================================================
--     uart_rx_decode                                                     
--     FSM decoding the sampled serial stream                              
-- ============================================================================
--  Author   : Chris C.              2026-11-07
-- VHDL-2008
-- ----------------------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;
use work.cust_type_pkg.ALL;


entity uart_rx is
	Generic (
		Stop_b_g 		: natural := 1;
		flow_ctrl_g		: boolean := false;
		data_bits_g		: integer := 8
	);
	Port (
		rx_serial_p : in STD_LOGIC;
		clk         : in STD_LOGIC;
		clk_rx_p  	: in STD_LOGIC;				-- x8 or x16 of baud rate
		rst_n_p	  	: in STD_LOGIC := '1';
		ready_p	  	: in STD_LOGIC;
		valid_p	  	: out STD_LOGIC := '0';		-- Keeps HIGH until next frame is detected
		data_rx_p 	: out STD_LOGIC_VECTOR (data_bits_g -1 downto 0) := (others => '0');
		-- frame_err_p and parity_err_p communicate errors in the received frame.  
		-- data_rx_p is communicated independently of the error signals
		frame_err_p	: out STD_LOGIC := '0';		-- Active if the stop bit is not HIGH at sampling point
		parity_err_p: out STD_LOGIC := '0'		-- Both flags get cleared once a new frame is detected
	);
end entity uart_rx;

architecture RTL of uart_rx is
	signal rx_meta_s	: STD_LOGIC := '0';
	signal rx_sync_s	: STD_LOGIC := '0';
	signal rx_prev_s	: STD_LOGIC := '0';
	signal falling_edge_s : STD_LOGIC := '0';
	signal valid_aux 	: STD_LOGIC := '0';
	constant oversampling_g : oversample_t := x16;	-- x16 rx ticks per bit
	constant parity_g		: parity_t := ODD;

	signal rx_state_s    	: state := IDLE;
	signal buffer_s			: STD_LOGIC_VECTOR (data_bits_g -1 downto 0) := (others => '0');
	signal st_detected_s 	: BOOLEAN := FALSE;
																				  
	signal half_bit_s		: BOOLEAN := FALSE;
	signal full_bit_s		: BOOLEAN := FALSE;
	signal bits_in_frame_s : natural := 0;

						 
	function verify_parity (frame2check_v: STD_LOGIC_VECTOR(data_bits_g -1 downto 0); parity_bit_v: STD_LOGIC) return BOOLEAN is
										 
								   
	variable calc_parity_v : STD_LOGIC := '0';
	begin
		case parity_g is
			when ODD =>
				for i in frame2check_v'range loop
					calc_parity_v := frame2check_v(i) xor calc_parity_v;
				end loop;
				if (calc_parity_v = NOT parity_bit_v) then
					return TRUE;
				end if;
			when EVEN =>
				for i in frame2check_v'range loop
					calc_parity_v := frame2check_v(i) xor calc_parity_v;
				end loop;
				if (calc_parity_v = parity_bit_v) then
					return TRUE;
				end if;				
			when MARK =>
				if (parity_bit_v='1')then
					return TRUE;
				end if;
			when SPACE =>
				if (parity_bit_v='0')then
					return TRUE;
				end if;
			when NONE =>
				return TRUE;
		end case;
		return FALSE;
	end function verify_parity;
	
begin

	process(valid_aux) begin
		valid_p <= valid_aux;
	end process;

	SYNC: process(clk)
	begin
		if rising_edge(clk) then
			rx_meta_s <= rx_serial_p;
			rx_sync_s <= rx_meta_s;
			rx_prev_s <= rx_sync_s;
		end if;
	end process;

	falling_edge_s <= rx_prev_s and not rx_sync_s; 


	FSM: process(clk, rst_n_p)
	begin
		if (rst_n_p = '0') then
			valid_aux		<= '0';
			rx_state_s	<= IDLE;
			buffer_s	<= (others => '0');
			data_rx_p 	<= (others => '0');
			frame_err_p 	<= '0';
			parity_err_p	<= '0';
			st_detected_s 	<= FALSE;				
		elsif rising_edge(clk) then
		  -- Detect the start edge even when it falls between oversampling ticks.
		  if clk_rx_p = '1' or rx_state_s = IDLE then
			case rx_state_s is
				when IDLE =>
					if (valid_aux = '1' AND ready_p = '1') then
						valid_aux <= '0';
					end if;
					if (falling_edge_s = '1') then
						-- When start is detected, previous frame signals are cleared		
						buffer_s	<= (others => '0');
						data_rx_p 	<= (others => '0');
						frame_err_p <= '0';
						parity_err_p <= '0';
						st_detected_s <= TRUE;
						rx_state_s <= START;
					end if;
				when START =>
					if (rx_serial_p = '1' AND half_bit_s = TRUE)then
						-- Start condition didnt hold at sampling point
						rx_state_s <= IDLE;
						st_detected_s <= FALSE;
					elsif (full_bit_s = TRUE) then
							rx_state_s <= DATA;
					end if;
				when DATA =>
					if (half_bit_s = TRUE AND bits_in_frame_s <= data_bits_g+1) then
						buffer_s(bits_in_frame_s - 1) <= rx_serial_p;
					end if;
					if (bits_in_frame_s = data_bits_g+1 AND full_bit_s = TRUE) then
						-- End of last data bit
						if (parity_g = NONE)then
							rx_state_s <= STOP;
						else
							rx_state_s <= PARITY;
			  
						end if;
					end if;
				when PARITY =>
					if (half_bit_s = TRUE) then
						  
						if (not verify_parity(buffer_s, rx_serial_p))then
							parity_err_p <= '1';
						end if;
					end if;
					if (full_bit_s = TRUE) then
						rx_state_s <= STOP;
					end if;
				when STOP =>
					if (half_bit_s = TRUE) then
						if (rx_serial_p = '0')then
							frame_err_p <= '1';
						end if;
					end if;
					if (full_bit_s = TRUE) then
						valid_aux <= '1';
						data_rx_p <= buffer_s;
						rx_state_s <= IDLE;	
						st_detected_s <= FALSE;		-- Set to false so halfbit process stops counting until next frame is detected
					end if;
			end case;
		  end if;
		end if;
	end process FSM;
	-- halfbit process counts the number of oversampling clock cycles and generates a half_bit and full_bit signal to be used by the FSM
	halfbit: process (clk, rst_n_p) 
	variable count_v : natural := 0;
	begin
		if (rst_n_p = '0') then
			count_v		:= 0;
			bits_in_frame_s	<= 0;
			half_bit_s	<= FALSE;
			full_bit_s <= FALSE;
		elsif rising_edge(clk) then
		  if st_detected_s = TRUE AND clk_rx_p = '1' then
			count_v := count_v + 1;
			case oversampling_g is
				when x8 =>
					if (count_v = 4) then
						half_bit_s <= TRUE;
					elsif (count_v = 8) then
						count_v := 0;
						bits_in_frame_s <= bits_in_frame_s + 1;
						full_bit_s <= TRUE;
					else
						half_bit_s <= FALSE;
						full_bit_s <= FALSE;
					end if;
				when x16 =>
					if (count_v = 8) then
						half_bit_s <= TRUE;
					elsif (count_v = 16) then
						count_v := 0;
						bits_in_frame_s <= bits_in_frame_s + 1;
						full_bit_s <= TRUE;
					else
						half_bit_s <= FALSE;
						full_bit_s <= FALSE;
					end if;					
			end case;
			if (rx_state_s = STOP AND full_bit_s = TRUE) then
				bits_in_frame_s <= 0;
			end if;
		  end if;
		end if;
	end process halfbit;
	
end architecture RTL;
