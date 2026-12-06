----------------------------------------------------------------------------------
-- Self-checking loopback testbench: baud-rate generator -> TX -> RX
-- Author: Luca Sebastian Iancu
--
-- 1. Sends 6 bytes TX -> RX at 115200 baud and checks that RX receives them
--    with rx_done = '1' and rx_error = '0'.
-- 2. Checks the length of one bit on the line (16 ticks = 16 x 54 clocks).
-- 3. Drives a frame with a wrong parity bit by hand and checks that RX
--    raises rx_error and not rx_done.
-- The simulation ends with "TEST PASSED" or stops at the first failed check.
-- In Vivado: set uart_loopback_tb as simulation top, then "run all".
-- Run time: about 1 ms of simulated time.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity uart_loopback_tb is
end uart_loopback_tb;

architecture sim of uart_loopback_tb is

    constant CLK_PERIOD : time := 10 ns;                       -- 100 MHz
    constant BIT_TIME   : time := 16 * 54 * CLK_PERIOD;        -- 115200 baud with DIV = 53

    signal clk, rst            : std_logic := '0';
    signal sel                 : std_logic_vector(1 downto 0) := "00";
    signal tick                : std_logic;
    signal d_in                : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_start, tx_done   : std_logic := '0';
    signal tx_line             : std_logic;
    signal rx_line             : std_logic;
    signal use_tx              : std_logic := '1';             -- '1': RX listens to TX, '0': to manual_line
    signal manual_line         : std_logic := '1';
    signal data                : std_logic_vector(7 downto 0);
    signal rx_done, rx_error   : std_logic;
    signal done_seen, err_seen : std_logic := '0';
    signal clr_flags           : std_logic := '0';
    signal sim_end             : std_logic := '0';

    type t_bytes is array (natural range <>) of std_logic_vector(7 downto 0);
    constant BYTES : t_bytes := (x"55", x"A5", x"00", x"FF", x"3C", x"01");
    constant BAD_BYTE : std_logic_vector(7 downto 0) := x"0F";

    function even_parity(v : std_logic_vector) return std_logic is
        variable p : std_logic := '0';
    begin
        for i in v'range loop
            p := p xor v(i);
        end loop;
        return p;
    end function;

begin

    clk <= not clk after CLK_PERIOD / 2 when sim_end = '0' else '0';
    rx_line <= tx_line when use_tx = '1' else manual_line;

    u_baud : entity work.Baudrate_generator
        port map (clk => clk, rst => rst, sel => sel, oversampling => tick);

    u_tx : entity work.tx
        port map (d_in => d_in, tx_start => tx_start, rst => rst, s_tick => tick,
                  clk => clk, tx_done => tx_done, tx => tx_line);

    u_rx : entity work.rx
        port map (clk => clk, rx => rx_line, clk_oversample => tick, rst => rst,
                  data => data, rx_done => rx_done, rx_error => rx_error);

    -- remember the one-clock pulses of RX (cleared by the stimulus with clr_flags)
    p_flags : process(clk)
    begin
        if rising_edge(clk) then
            if clr_flags = '1' then
                done_seen <= '0';
                err_seen  <= '0';
            else
                if rx_done = '1' then done_seen <= '1'; end if;
                if rx_error = '1' then err_seen <= '1'; end if;
            end if;
        end if;
    end process;

    p_stim : process
        variable t1, t2 : time;
    begin
        rst <= '1';
        wait for 100 ns;
        wait until rising_edge(clk);
        rst <= '0';
        wait for 1 us;

        -- 1. loopback
        for i in BYTES'range loop
            wait until rising_edge(clk);
            clr_flags <= '1';
            d_in      <= BYTES(i);
            tx_start  <= '1';
            wait until rising_edge(clk);
            clr_flags <= '0';
            tx_start  <= '0';

            wait until tx_done = '1';
            wait for 2 * BIT_TIME;       -- leave RX time to finish its stop bit

            assert done_seen = '1'
                report "RX did not raise rx_done for byte " & integer'image(i) severity failure;
            assert err_seen = '0'
                report "RX raised rx_error for byte " & integer'image(i) severity failure;
            assert data = BYTES(i)
                report "RX received a wrong value for byte " & integer'image(i) severity failure;
            report "byte " & integer'image(i) & " OK";
        end loop;

        -- 2. length of one data bit on the line
        -- x"01" is sent as: start 0 | bit0 1 | bit1 0 ... so bit 0 is a clean '1' pulse
        wait until rising_edge(clk);
        d_in     <= x"01";
        tx_start <= '1';
        wait until rising_edge(clk);
        tx_start <= '0';
        wait until tx_line = '0';                 -- start bit begins
        wait until tx_line = '1';                 -- bit 0 begins
        t1 := now;
        wait until tx_line = '0';                 -- bit 1 begins
        t2 := now;
        assert (t2 - t1) = BIT_TIME
            report "one bit should last exactly 16 ticks = 864 clocks" severity failure;
        wait until tx_done = '1';
        wait for 2 * BIT_TIME;
        report "bit timing OK";

        -- 3. frame with a wrong parity bit, driven by hand
        use_tx <= '0';
        wait until rising_edge(clk);
        clr_flags <= '1';
        wait until rising_edge(clk);
        clr_flags <= '0';
        manual_line <= '0';  wait for BIT_TIME;                      -- start bit
        for b in 0 to 7 loop                                         -- data, LSB first
            manual_line <= BAD_BYTE(b);  wait for BIT_TIME;
        end loop;
        manual_line <= not even_parity(BAD_BYTE);  wait for BIT_TIME; -- WRONG parity
        manual_line <= '1';  wait for 2 * BIT_TIME;                  -- stop bit + idle
        assert err_seen = '1'
            report "RX did not detect the wrong parity" severity failure;
        assert done_seen = '0'
            report "RX raised rx_done for a frame with wrong parity" severity failure;
        report "parity error detection OK";

        report "TEST PASSED";
        sim_end <= '1';   -- stops the clock, so the simulation ends by itself
        wait;
    end process;

end sim;
