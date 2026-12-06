----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 28.03.2026 00:12:29
-- Design Name: 
-- Module Name: rising_edge_detector - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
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

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
--use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity rising_edge_detector is
    Port ( Clk : in STD_LOGIC;
           rst:in std_logic;
           D : in STD_LOGIC;
           QR : out STD_LOGIC);
end rising_edge_detector;

architecture Behavioral of rising_edge_detector is

component dff is
    Port ( D : in STD_LOGIC;
           rst:in std_logic;
           Clk : in STD_LOGIC;
           Q : out STD_LOGIC);
end component;

signal synchronizer_out:std_logic :='0';
signal delayer_out:std_logic :='0';
begin

synchronizer : dff port map 
(D => D,
rst=>rst,
Q => synchronizer_out,
Clk => Clk);

delayer: dff port map
(D => synchronizer_out,
rst=>rst,
Q => delayer_out,
Clk => Clk);

QR <= D and not(delayer_out);

end Behavioral;

