library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity Inv_Sbox_Func is
port(
	sbox_nipple : in std_logic_vector(3 downto 0);
	XORed_nipple : out std_logic_vector(3 downto 0)
	);
end entity;
architecture Inv_Sbox_Func_arch of Inv_Sbox_Func is
-- Defining RM as an array of array
type RM is array (0 to 15) of std_logic_vector(3 downto 0);
-- constant because ROM is read only
constant ISBox : RM :=(	"0101", -- 0 -> 5
								"1110", -- 1 -> E
								"1111", -- 2 -> F
								"1000", -- 3 -> 8
								"1100", -- 4 -> C
								"0001", -- 5 -> 1
								"0010", -- 6 -> 2
								"1101", -- 7 -> D
								"1011", -- 8 -> B
								"0100", -- 9 -> 4
								"0110", -- A -> 6
								"0011", -- B -> 3
								"0000", -- C -> 0
								"0111", -- D -> 7
								"1001", -- E -> 9
								"1010"  -- F -> A
								);
begin
	XORed_nipple <= ISBox(to_integer(unsigned(sbox_nipple)));
end architecture;