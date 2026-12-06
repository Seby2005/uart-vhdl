----------------------------------------------------------------------------------
-- UART receiver (8 data bits, even parity, 1 stop bit = 8E1), Moore FSM
-- Author: Luca Sebastian Iancu
--
-- clk_oversample comes from the baud-rate generator at 16 x the baud rate.
-- Each bit is sampled in its middle: 8 ticks after the falling edge of the
-- start bit, then every 16 ticks.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity rx is
    Port ( clk            : in  STD_LOGIC;                     -- system clock
           rx             : in  STD_LOGIC;                     -- serial line (asynchronous)
           clk_oversample : in  STD_LOGIC;                     -- oversampling tick (16 x baud rate)
           rst            : in  STD_LOGIC;                     -- asynchronous reset, active high
           data           : out STD_LOGIC_VECTOR (7 downto 0); -- last received byte
           rx_done        : out STD_LOGIC;                     -- one-clock pulse: frame received correctly
           rx_error       : out STD_LOGIC);                    -- one-clock pulse: parity or stop-bit error
end rx;

architecture Behavioral of rx is

    -- Even parity bit expected for a byte (see tx.vhd)
    function even_parity(v : std_logic_vector) return std_logic is
        variable p : std_logic := '0';
    begin
        for i in v'range loop
            p := p xor v(i);
        end loop;
        return p;
    end function;

    component rising_edge_detector is
        Port ( clk : in STD_LOGIC;
               rst : in STD_LOGIC;
               D   : in STD_LOGIC;
               QR  : out STD_LOGIC);
    end component;

    type t_state is (Idle, Start, Sample, Parity, Stop);
    signal state, next_state     : t_state := Idle;
    signal cnt, cnt_reg          : integer range 0 to 16 := 0;  -- oversampling ticks inside a bit
    signal cnt_bit, cnt_bit_reg  : integer range 0 to 8  := 0;  -- data bits received
    signal out_qr                : std_logic := '0';
    signal shift_reg, next_shift : std_logic_vector(7 downto 0) := (others => '0');
    signal data_reg, next_data   : std_logic_vector(7 downto 0) := (others => '0');
    signal done_reg, next_done   : std_logic := '0';
    signal err_reg, next_err     : std_logic := '0';
    signal bad_reg, next_bad     : std_logic := '0';            -- '1' if the parity of this frame was wrong
    signal rx_meta, rx_s         : std_logic := '1';            -- 2-flip-flop synchronizer for rx

begin

    rising_edge_detector_clk_oversample : rising_edge_detector port map
        (D   => clk_oversample,
         rst => rst,
         QR  => out_qr,
         clk => clk);

    -- rx comes from outside the chip: synchronize it before using it
    p_sync : process(clk, rst)
    begin
        if rst = '1' then
            rx_meta <= '1';
            rx_s    <= '1';
        elsif rising_edge(clk) then
            rx_meta <= rx;
            rx_s    <= rx_meta;
        end if;
    end process;

    -- Registers
    p_state_transition : process(clk, rst)
    begin
        if rst = '1' then
            state       <= Idle;
            cnt_reg     <= 0;
            cnt_bit_reg <= 0;
            shift_reg   <= (others => '0');
            data_reg    <= (others => '0');
            done_reg    <= '0';
            err_reg     <= '0';
            bad_reg     <= '0';
        elsif rising_edge(clk) then
            state       <= next_state;
            cnt_reg     <= cnt;
            cnt_bit_reg <= cnt_bit;
            shift_reg   <= next_shift;
            data_reg    <= next_data;
            done_reg    <= next_done;
            err_reg     <= next_err;
            bad_reg     <= next_bad;
        end if;
    end process p_state_transition;

    -- Next-state logic
    p_next_state_logic : process(state, rx_s, out_qr, cnt_reg, cnt_bit_reg, shift_reg, data_reg, bad_reg)
    begin
        next_state <= state;
        cnt        <= cnt_reg;
        cnt_bit    <= cnt_bit_reg;
        next_shift <= shift_reg;
        next_data  <= data_reg;
        next_done  <= '0';
        next_err   <= '0';
        next_bad   <= bad_reg;

        case state is
            when Idle =>
                cnt      <= 0;
                cnt_bit  <= 0;
                next_bad <= '0';
                if rx_s = '0' then                       -- falling edge: possible start bit
                    next_state <= Start;
                end if;

            when Start =>
                if out_qr = '1' then
                    cnt <= cnt_reg + 1;
                end if;
                if cnt_reg = 8 then                      -- middle of the start bit
                    cnt        <= 0;
                    next_state <= Sample;
                end if;
                if rx_s = '1' then                       -- line went back high: noise, not a start bit
                    next_state <= Idle;
                end if;

            when Sample =>
                if out_qr = '1' then
                    cnt <= cnt_reg + 1;
                end if;
                if cnt_reg = 16 then                     -- middle of a data bit
                    cnt        <= 0;
                    next_shift <= rx_s & shift_reg(7 downto 1);   -- LSB arrives first
                    cnt_bit    <= cnt_bit_reg + 1;
                end if;
                if cnt_bit_reg = 8 then
                    cnt_bit    <= 0;
                    next_data  <= shift_reg;
                    next_state <= Parity;
                end if;

            when Parity =>
                if out_qr = '1' then
                    cnt <= cnt_reg + 1;
                end if;
                if cnt_reg = 16 then
                    cnt        <= 0;
                    next_state <= Stop;                  -- wait for the stop bit in both cases
                    if even_parity(shift_reg) /= rx_s then
                        next_err <= '1';                 -- parity mismatch
                        next_bad <= '1';                 -- so no rx_done for this frame
                    end if;
                end if;

            when Stop =>
                if out_qr = '1' then
                    cnt <= cnt_reg + 1;
                end if;
                if cnt_reg = 16 then
                    cnt        <= 0;
                    next_state <= Idle;
                    if rx_s = '0' then
                        next_err  <= '1';                -- stop bit missing (framing error)
                    elsif bad_reg = '0' then
                        next_done <= '1';                -- valid stop bit and correct parity
                    end if;
                end if;
        end case;
    end process p_next_state_logic;

    data     <= data_reg;
    rx_done  <= done_reg;
    rx_error <= err_reg;

end Behavioral;
