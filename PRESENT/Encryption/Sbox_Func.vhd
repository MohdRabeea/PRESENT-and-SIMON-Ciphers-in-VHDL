library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity Sbox_Func is
port(
	XORed_nipple : in std_logic_vector(3 downto 0);
	Sbox_nipple : out std_logic_vector(3 downto 0)
	);
end entity;
architecture Sbox_Func_arch of Sbox_Func is
-- Defining RM as an array of array
type RM is array (0 to 15) of std_logic_vector(3 downto 0);
-- constant because ROM is read only
constant SBox : RM :=(	"1100", -- 0 -> C
								"0101", -- 1 -> 5
								"0110", -- 2 -> 6
								"1011", -- 3 -> B
								"1001", -- 4 -> 9
								"0000", -- 5 -> 0
								"1010", -- 6 -> A
								"1101", -- 7 -> D
								"0011", -- 8 -> 3
								"1110", -- 9 -> E
								"1111", -- A -> F
								"1000", -- B -> 8
								"0100", -- C -> 4
								"0111", -- D -> 7
								"0001", -- E -> 1
								"0010"  -- F -> 2
								);
begin
	Sbox_nipple <= Sbox(to_integer(unsigned(XORed_nipple)));
end architecture;
		
