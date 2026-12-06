----------------------------------------------------------------------------------
-- Baud-rate generator: one oversampling tick (16 x baud rate) from a 100 MHz clock
-- Author: Luca Sebastian Iancu
--
-- sel | baud rate
-- 00  | 115200
-- 01  | 19200
-- 11  | 9600
-- 10  | 4800
--
-- When sel changes, the divider counter is reset for one clock, so it never
-- has to count past a new, smaller division value.
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity Baudrate_generator is
    Port ( clk, rst     : in  STD_LOGIC;                      -- 100 MHz clock, asynchronous reset (active high)
           sel          : in  STD_LOGIC_VECTOR (1 downto 0);  -- baud-rate selection
           oversampling : out STD_LOGIC);                     -- one-clock tick at 16 x baud rate
end Baudrate_generator;

architecture Behavioral of Baudrate_generator is

    component clock_divider is
        Port ( DIV1             : in  std_logic_vector (15 downto 0);
               clk, rst         : in  STD_LOGIC;
               oversampling_clk : out STD_LOGIC );
    end component;

    component mux_2x2x16bit is
        Port ( sel            : in  STD_LOGIC_VECTOR (1 downto 0);
               oversample_div : out STD_LOGIC_VECTOR (15 downto 0));
    end component;

    signal os_div, os_div_reg : std_logic_vector(15 downto 0) := (others => '0');
    signal change_rst         : std_logic := '0';   -- registered, so the reset has no glitches
    signal rst_div            : std_logic;

begin

    multiplexer_2x2x16 : mux_2x2x16bit
        port map ( sel            => sel,
                   oversample_div => os_div);

    clock_div : clock_divider
        port map ( clk              => clk,
                   DIV1             => os_div,
                   rst              => rst_div,
                   oversampling_clk => oversampling);

    -- Detect a change of the division value
    process(clk)
    begin
        if rising_edge(clk) then
            os_div_reg <= os_div;
            if os_div /= os_div_reg then
                change_rst <= '1';
            else
                change_rst <= '0';
            end if;
        end if;
    end process;

    rst_div <= rst or change_rst;

end Behavioral;
