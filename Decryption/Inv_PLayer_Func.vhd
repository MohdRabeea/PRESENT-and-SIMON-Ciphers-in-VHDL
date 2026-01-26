library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity Inv_PLayer_Func is
port(
	next_state : in std_logic_vector(63 downto 0);
	Sboxed_state : out std_logic_vector(63 downto 0)
	);
end entity;
architecture Inv_PLayer_Func_arch of Inv_PLayer_Func is
begin
	process(next_state)
	variable tmp : std_logic_vector(63 downto 0);
   variable pos : integer range 0 to 63;
   begin
	
        -- Bits 0..62 use P(i) = (16*i) mod 63
        for i in 0 to 62 loop
            pos := (16 * i) mod 63;
            tmp(i) := next_state(pos);
        end loop;

        -- Bit 63 maps to itself
        tmp(63) := next_state(63);

        sboxed_state <= tmp;
    end process;
end architecture;
	