-- Self-checking testbench for SIMON_ENCRYPTION.
-- Vectors marked "official" come from the published specification.
-- Vectors marked "reference model" were generated with an independent
-- Python implementation of the cipher (see "Verification" in README.md).

entity tb_simon_encryption is
end entity;

architecture sim of tb_simon_encryption is
    constant CLK_PERIOD : time := 10 ns;
    constant WAIT_CYCLES : natural := 100;  -- longer than the core's latency

    signal clk, rst, start : bit := '0';
    signal din, dout : bit_vector(63 downto 0) := (others => '0');
    signal key : bit_vector(127 downto 0) := (others => '0');
    signal sim_done : boolean := false;

    type vector_t is record
        p : bit_vector(63 downto 0);
        c : bit_vector(63 downto 0);
        k : bit_vector(127 downto 0);
    end record;
    type vector_array_t is array (natural range <>) of vector_t;

    constant VECTORS : vector_array_t := (
        (x"656B696C20646E75", x"44C8FC20B9DFA07A", x"1B1A1918131211100B0A090803020100"),  -- 0: official
        (x"7D836E77AF67D461", x"FA42379662A6CEF3", x"65B00A2D35D148805071950EADEC6F11"),  -- 1: reference model
        (x"59001AC9406329BC", x"DF81007A7F189E6B", x"5B4C8012EDE7BD0CFFB88309FADB8908"),  -- 2: reference model
        (x"60581CCACE1D62E0", x"491C84359EEBED2A", x"A341738C837A7935BEF7E268FFE976AB"),  -- 3: reference model
        (x"B91DDDD91389B372", x"0AFD035ED3F67397", x"89BE9C1C8EB5140F16F4488157241955"),  -- 4: reference model
        (x"49A047DC4AC87FC0", x"CCC40A67DB54BB14", x"A51149BBE060A72424114258751B4C83"),  -- 5: reference model
        (x"B766FF10B437BDB5", x"74A7FDDC80186476", x"D9090B89065550964F1A8A1D93D20470"),  -- 6: reference model
        (x"5E6C9992B5FB12E0", x"8D5A47BC615E4F3F", x"173714726C1672297608D9425D111A9D"),  -- 7: reference model
        (x"E41686CD66160227", x"D4560598CD029986", x"DE0279E17F9AC0988DF05F2595F19A51")   -- 8: reference model
    );
begin
    clk <= not clk after CLK_PERIOD / 2 when not sim_done;

    dut : entity work.SIMON_ENCRYPTION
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
            report "SIMON_ENCRYPTION: ALL " & integer'image(VECTORS'length) & " VECTORS PASSED";
        else
            report "SIMON_ENCRYPTION: " & integer'image(errors) & " VECTOR(S) FAILED" severity failure;
        end if;
        sim_done <= true;
        wait;
    end process;
end architecture;
