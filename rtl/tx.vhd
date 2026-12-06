----------------------------------------------------------------------------------
-- UART transmitter (8 data bits, even parity, 1 stop bit = 8E1)
-- Author: Luca Sebastian Iancu
--
-- s_tick comes from the baud-rate generator at 16 x the baud rate,
-- so every UART bit lasts 16 ticks.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tx is
  Port ( d_in     : in  std_logic_vector(7 downto 0);  -- byte to send, sampled when tx_start = '1'
         tx_start : in  std_logic;                     -- start a frame (accepted only in Idle)
         rst      : in  std_logic;                     -- asynchronous reset, active high
         s_tick   : in  std_logic;                     -- oversampling tick (16 x baud rate)
         clk      : in  std_logic;                     -- system clock
         tx_done  : out std_logic;                     -- one-clock pulse at the end of the stop bit
         tx       : out std_logic );                   -- serial line, '1' when idle
end tx;

architecture Behavioral of tx is

    -- Even parity bit: '1' when d has an odd number of '1's,
    -- so data + parity always contain an even number of '1's.
    function even_parity(d : std_logic_vector) return std_logic is
        variable p : std_logic := '0';
    begin
        for i in d'range loop
            p := p xor d(i);
        end loop;
        return p;
    end function;

    type t_state is (Idle, Start, Data, Parity, Stop);
    signal state, next_state     : t_state := Idle;
    signal n_reg, next_n         : integer range 0 to 7  := 0;   -- index of the data bit being sent
    signal tick_reg, next_tick   : integer range 0 to 15 := 0;   -- ticks counted inside the current bit
    signal d_temp, next_d_temp   : std_logic_vector(7 downto 0) := (others => '0');
    signal par_reg, next_par     : std_logic := '0';
    signal tx_reg, next_tx       : std_logic := '1';
    signal tx_done_reg, next_tx_done : std_logic := '0';
    signal bit_end               : std_logic;                    -- '1' on the 16th tick of a bit
begin

    bit_end <= '1' when (s_tick = '1' and tick_reg = 15) else '0';

    -- Registers
    clk_proc : process(clk, rst)
    begin
        if rst = '1' then
            state       <= Idle;
            n_reg       <= 0;
            tick_reg    <= 0;
            d_temp      <= (others => '0');
            par_reg     <= '0';
            tx_reg      <= '1';
            tx_done_reg <= '0';
        elsif rising_edge(clk) then
            state       <= next_state;
            n_reg       <= next_n;
            tick_reg    <= next_tick;
            d_temp      <= next_d_temp;
            par_reg     <= next_par;
            tx_reg      <= next_tx;
            tx_done_reg <= next_tx_done;
        end if;
    end process;

    -- Next-state logic
    comb_proc : process(state, tx_start, s_tick, d_in, n_reg, tick_reg, d_temp, par_reg, bit_end)
    begin
        next_state   <= state;
        next_n       <= n_reg;
        next_d_temp  <= d_temp;
        next_par     <= par_reg;
        next_tx      <= '1';
        next_tx_done <= '0';

        -- count oversampling ticks: 0..15, then wrap
        next_tick <= tick_reg;
        if s_tick = '1' then
            if tick_reg = 15 then
                next_tick <= 0;
            else
                next_tick <= tick_reg + 1;
            end if;
        end if;

        case state is
            when Idle =>
                next_tick   <= 0;
                next_d_temp <= d_in;               -- keep a copy of the byte
                next_par    <= even_parity(d_in);  -- parity is computed before the byte is shifted out
                if tx_start = '1' then
                    next_state <= Start;
                end if;

            when Start =>
                next_tx <= '0';
                next_n  <= 0;
                if bit_end = '1' then
                    next_state <= Data;
                end if;

            when Data =>
                next_tx <= d_temp(0);              -- LSB first
                if bit_end = '1' then
                    if n_reg = 7 then
                        next_state <= Parity;
                    else
                        next_d_temp <= '0' & d_temp(7 downto 1);
                        next_n      <= n_reg + 1;
                    end if;
                end if;

            when Parity =>
                next_tx <= par_reg;
                if bit_end = '1' then
                    next_state <= Stop;
                end if;

            when Stop =>
                next_tx <= '1';
                if bit_end = '1' then
                    next_tx_done <= '1';
                    next_state   <= Idle;
                end if;
        end case;
    end process;

    tx      <= tx_reg;
    tx_done <= tx_done_reg;

end Behavioral;
