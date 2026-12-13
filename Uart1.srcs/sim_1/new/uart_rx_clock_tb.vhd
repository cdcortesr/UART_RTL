library ieee;
use ieee.std_logic_1164.all;
use std.env.all;

entity uart_rx_clock_tb is
end entity;

architecture test of uart_rx_clock_tb is
    signal clk : std_logic := '0';
    signal tick : std_logic := '0';
    signal reset_n : std_logic := '0';
    signal serial_in : std_logic := '1';
    signal ready : std_logic := '0';
    signal valid : std_logic;
    signal data : std_logic_vector(7 downto 0);
    signal frame_error, parity_error : std_logic;
begin
    clk <= not clk after 5 ns;

    process(clk)
        variable count : natural range 0 to 3 := 0;
    begin
        if rising_edge(clk) then
            tick <= '0';
            if count = 3 then
                tick <= '1';
                count := 0;
            else
                count := count + 1;
            end if;
        end if;
    end process;

    dut : entity work.uart_rx
        port map (
            rx_serial_p => serial_in, clk => clk, clk_rx_p => tick,
            rst_n_p => reset_n, ready_p => ready, valid_p => valid,
            data_rx_p => data, frame_err_p => frame_error,
            parity_err_p => parity_error
        );

    process
        procedure send_frame(value : std_logic_vector(7 downto 0);
                             bad_parity : boolean; stop_bit : std_logic) is
            variable parity : std_logic := '1';
        begin
            serial_in <= '0';
            wait for 640 ns;
            for i in 0 to 7 loop
                serial_in <= value(i);
                parity := parity xor value(i);
                wait for 640 ns;
            end loop;
            if bad_parity then
                parity := not parity;
            end if;
            serial_in <= parity;
            wait for 640 ns;
            serial_in <= stop_bit;
            wait for 640 ns;
            serial_in <= '1';
        end procedure;

        procedure check_frame(value : std_logic_vector(7 downto 0);
                              expected_parity_error, expected_frame_error : std_logic) is
        begin
            if valid /= '1' then
                wait until valid = '1' for 1 us;
            end if;
            assert valid = '1' report "Timed out waiting for received frame" severity failure;
            assert data = value report "Received incorrect data" severity failure;
            assert parity_error = expected_parity_error report "Incorrect parity flag" severity failure;
            assert frame_error = expected_frame_error report "Incorrect frame flag" severity failure;
            ready <= '1';
            wait for 30 ns;
            ready <= '0';
            wait for 100 ns;
            assert valid = '0' report "Valid did not clear on handshake" severity failure;
        end procedure;
    begin
        wait for 100 ns;
        reset_n <= '1';
        wait for 107 ns;
        send_frame(x"A5", false, '1');
        check_frame(x"A5", '0', '0');
        wait for 320 ns;
        send_frame(x"B2", true, '0');
        check_frame(x"B2", '1', '1');
        report "uart_rx_clock_tb passed" severity note;
        finish;
    end process;
end architecture;
