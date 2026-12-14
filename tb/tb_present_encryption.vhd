-- Self-checking testbench for PRESENT_ENCRYPTION.
-- Vectors marked "official" come from the published specification.
-- Vectors marked "reference model" were generated with an independent
-- Python implementation of the cipher (see "Verification" in README.md).
library ieee;
use ieee.std_logic_1164.all;

entity tb_present_encryption is
end entity;

architecture sim of tb_present_encryption is
    constant CLK_PERIOD : time := 10 ns;
    constant WAIT_CYCLES : natural := 100;  -- longer than the core's latency

    signal clk, rst, start : std_logic := '0';
    signal din, dout : std_logic_vector(63 downto 0) := (others => '0');
    signal key : std_logic_vector(79 downto 0) := (others => '0');
    signal sim_done : boolean := false;

    type vector_t is record
        p : std_logic_vector(63 downto 0);
        c : std_logic_vector(63 downto 0);
        k : std_logic_vector(79 downto 0);
    end record;
    type vector_array_t is array (natural range <>) of vector_t;

    constant VECTORS : vector_array_t := (
        (x"0000000000000000", x"5579C1387B228445", x"00000000000000000000"),  -- 0: official
        (x"0000000000000000", x"E72C46C0F5945049", x"FFFFFFFFFFFFFFFFFFFF"),  -- 1: official
        (x"FFFFFFFFFFFFFFFF", x"A112FFC72F68417B", x"00000000000000000000"),  -- 2: official
        (x"FFFFFFFFFFFFFFFF", x"3333DCD3213210D2", x"FFFFFFFFFFFFFFFFFFFF"),  -- 3: official
        (x"51C9BC701E7EA419", x"AE7399C8B7F0DD04", x"8306F38B2FFC80A4DF5A"),  -- 4: reference model
        (x"DC28FF90A5AEC797", x"9972CA249A67805B", x"E2551A466884F3F49249"),  -- 5: reference model
        (x"E512148239292D22", x"7DBE241F30AA034B", x"8E7A9F19950499DD251D"),  -- 6: reference model
        (x"C88B28756BAD6BE2", x"C8B3B1BF30851B94", x"D7A78C3D5F169293DE8F"),  -- 7: reference model
        (x"C6CD75E9BB049A79", x"CEEF367A11DD01EB", x"C0437DABE929C4A334BF"),  -- 8: reference model
        (x"96263AE6C5E818FA", x"DE9FDB1EBBC0C88A", x"00A63D6C51E370EB9A0A"),  -- 9: reference model
        (x"14AA4E719D3C7DEC", x"72831611C371EE10", x"D117498893101C593AF5"),  -- 10: reference model
        (x"731C94521919E93A", x"44823BE1C335575D", x"E416D094499602F0EE99")   -- 11: reference model
    );
begin
    clk <= not clk after CLK_PERIOD / 2 when not sim_done;

    dut : entity work.PRESENT_ENCRYPTION
        port map (
            clk => clk, RST => rst, start => start,
            plain_text => din, input_key => key, cipher_text => dout
        );

    stimulus : process
        variable errors  : natural := 0;
        variable latency : natural := 0;
    begin
        rst <= '1';
        wait for 2 * CLK_PERIOD;
        rst <= '0';
        wait until clk = '1';

        for i in VECTORS'range loop
            din <= VECTORS(i).p;
            key <= VECTORS(i).k;
            wait until clk = '0';
            start <= '1';
            latency := 0;
            for cyc in 1 to WAIT_CYCLES loop
                wait until clk = '1';
                wait for 1 ns;  -- let registered outputs settle
                if latency = 0 and dout = VECTORS(i).c then
                    latency := cyc;
                end if;
            end loop;

            if dout = VECTORS(i).c then
                report "Vector " & integer'image(i) & " PASS: got " & to_hstring(dout);
            else
                report "Vector " & integer'image(i) & " FAIL: got " & to_hstring(dout) &
                       ", expected " & to_hstring(VECTORS(i).c) severity error;
                errors := errors + 1;
            end if;
            if i = 0 then
                report "Latency: output valid " & integer'image(latency) &
                       " clock cycles after start is sampled";
            end if;

            wait until clk = '0';
            start <= '0';
            for cyc in 1 to 3 loop
                wait until clk = '1';
            end loop;
        end loop;

        if errors = 0 then
            report "PRESENT_ENCRYPTION: ALL " & integer'image(VECTORS'length) & " VECTORS PASSED";
        else
            report "PRESENT_ENCRYPTION: " & integer'image(errors) & " VECTOR(S) FAILED" severity failure;
        end if;
        sim_done <= true;
        wait;
    end process;
end architecture;
