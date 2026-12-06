----------------------------------------------------------------------------------
-- Company:				CPE Lyon
-- Engineer: 			Bertrand Gaillet; Ethan LY--MICHAUX
-- 
-- Create Date:		13:51 - 10/02/25
-- Design Name: 		behavioral
-- Module Name:		mux_16x1x4bit - behavioral 
-- Project Name:		mux_16x1x4bit
-- Target Devices: 	
-- Description: 		16:4-bit Multiplexer
--
-- Dependencies: 		
--
-- Revision: 			
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity mux_2x2x16bit is
    Port ( sel : in  STD_LOGIC_VECTOR (1 downto 0);	  
           oversample_div : out  STD_LOGIC_VECTOR (15 downto 0));
end mux_2x2x16bit;

architecture behavioral of mux_2x2x16bit is

begin
	-- The clock divider counts 0..DIV, so one tick every DIV+1 clocks.
	-- DIV = 100 MHz / (baud x 16) - 1   (values corrected by L. S. Iancu: they were 1 too high)
	with sel(1 downto 0) select
	oversample_div(15 downto 0) <= 	    std_logic_vector(to_unsigned(53,   16)) when "00",  -- 115200 baud (+0.47 %)
							std_logic_vector(to_unsigned(325,  16)) when "01",  -- 19200 baud  (-0.15 %)
							std_logic_vector(to_unsigned(650,  16)) when "11",  -- 9600 baud   (+0.01 %)
							std_logic_vector(to_unsigned(1301, 16)) when "10",  -- 4800 baud   (+0.01 %)
							std_logic_vector(to_unsigned(53,   16)) when others;
end behavioral;

-- demux0_16bit
