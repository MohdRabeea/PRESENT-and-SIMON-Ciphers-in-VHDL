library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;
entity PLayer_Func is
port (
	Sboxed_state : in std_logic_vector(63 downto 0);
	next_state : out std_Logic_vector(63 downto 0)
	);
end entity;
architecture PLayer_Func_arch of PLayer_Func is
begin
	process(Sboxed_state)
	variable tmp : std_logic_vector(63 downto 0);
   variable pos : integer;
   begin
        -- Bits 0..62 use P(i) = (16*i) mod 63
        for i in 0 to 62 loop
            pos := (16 * i) mod 63;
            tmp(pos) := Sboxed_state(i);
        end loop;

        -- Bit 63 maps to itself
        tmp(63) := Sboxed_state(63);

        next_state <= tmp;
    end process;
end architecture;
