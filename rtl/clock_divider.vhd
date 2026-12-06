--------------------------------------------------------------
-- company:         CPE Lyon
-- Engineer:        Dana Desalmand-Ducastel
--
-- Create Date:     14:15  17/02/2025
-- Module Name:     
-- Project Name:    
-- Target Devices:
-- Description:     
--
-- Dependencies:
--
-- Revision:
-- Revision 0.01 - File Created
-- Additional comments:
--
--------------------------------------------------------------

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity clock_divider is
    Port (    DIV1 : in std_logic_vector (15 downto 0);
			  clk,rst : in STD_LOGIC;
			  oversampling_clk : out STD_LOGIC );
end clock_divider;

architecture behavioural of clock_divider is

signal counter1 : unsigned (15 downto 0):= "0000000000000000";

begin
    
	process(clk,rst)
	begin 
	    if (rst = '1') then
				counter1 <= "0000000000000000";
				oversampling_clk <= '0';
	    elsif rising_edge(clk) then
			if (counter1 = unsigned(DIV1)) then
				counter1 <= "0000000000000000";
				oversampling_clk <= '1';
			else 
				counter1 <= counter1 + 1;
				oversampling_clk <= '0';
			end if;
		end if;
	end process;
	
end behavioural;
