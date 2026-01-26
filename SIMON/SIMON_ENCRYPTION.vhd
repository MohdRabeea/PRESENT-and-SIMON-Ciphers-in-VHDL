entity SIMON_ENCRYPTION is
    port(
        clk, RST, start : in  bit; --RST is asynchronous
        plain_text      : in  bit_vector(63 downto 0); -- 64 bits
        input_key       : in  bit_vector(127 downto 0); -- 128 bits
        cipher_text     : out bit_vector(63 downto 0) -- 64 bits
    );
end entity;

architecture SIMON_ENCRYPTION_arch of SIMON_ENCRYPTION is

    -- constants
    constant c  : bit_vector(31 downto 0) := x"FFFFFFFC";
    constant Z3 : bit_vector(0 to 61) :=
        "11011011101011000110010111100000010010001010011100110100001111";

    -- FSM
    type FSM_state is (IDLE, LOAD, ROUND, DONE);
    signal current_state, next_FSM_state : FSM_state;

    -- Round counter: 0 .. 43  (44 rounds)
    signal round_cnt : integer range 0 to 43;

    -- State 
    signal state_reg, state_next : bit_vector(63 downto 0) := (others => '0');
    signal x, y                  : bit_vector(31 downto 0);

    -- Key schedule storage
    type keys is array (0 to 43) of bit_vector(31 downto 0);
    signal round_key : keys := (others => (others => '0'));

    -- Current round key
    signal k      : bit_vector(31 downto 0) := (others => '0');

    signal z_bit  : bit := '0';
    signal z_ext  : bit_vector(31 downto 0);

begin

    --------------------------------------------------------------------
    -- FSM next-state logic
    --------------------------------------------------------------------
    process(current_state, start, round_cnt)
    begin
        next_FSM_state <= current_state;  -- default

        case current_state is
            when IDLE =>
                if (start = '1') then
                    next_FSM_state <= LOAD;
                else
                    next_FSM_state <= IDLE;
                end if;

            when LOAD =>
                -- Go to ROUND after loading
                next_FSM_state <= ROUND;

            when ROUND =>
                if (round_cnt = 43) then
                    next_FSM_state <= DONE;
                else
                    next_FSM_state <= ROUND;
                end if;

            when DONE =>
                -- Wait for start to go low then high again
                if (start = '0') then
                    next_FSM_state <= IDLE;
                else
                    next_FSM_state <= DONE;
                end if;
        end case;
    end process;

    --------------------------------------------------------------------
    -- Sequential process: registers, FSM state, round counter, keys
    --------------------------------------------------------------------
    process(clk, RST)
    begin
        if (RST = '1') then
            state_reg      <= (others => '0');
            round_cnt      <= 0;
            current_state  <= IDLE;
            round_key      <= (others => (others => '0'));

        elsif (clk'event and clk = '1') then
            current_state <= next_FSM_state;

            case current_state is

                when IDLE =>
                    if (start = '1') then
                        -- load plaintext and master key
                        state_reg <= plain_text;
                        round_cnt <= 0;

                        -- split 128-bit input key into 4×32-bit words: k0,k1,k2,k3
                        -- here we store them in round_key(0..3) as k0..k3
                        round_key(0) <= input_key(31  downto 0);
                        round_key(1) <= input_key(63  downto 32);
                        round_key(2) <= input_key(95  downto 64);
                        round_key(3) <= input_key(127 downto 96);
                    end if;

                when LOAD =>
                    -- nothing, just move to ROUND in the next cycle
                    null;

                when ROUND =>
                    -- update state
                    state_reg <= state_next;

                    -- Store newly generated key for this round (for i >= 4)
                    if (round_cnt >= 4) then
                       round_key(round_cnt) <= k;
                    end if;

                    -- Increment round counter until last round
                    if (round_cnt < 43) then
                        round_cnt <= round_cnt + 1;
                    end if;

                when DONE =>
                    -- Hold state_reg and keys; wait for new start
                    null;

            end case;
        end if;
    end process;

    --------------------------------------------------------------------
    -- State split: X (left 32 bits), Y (right 32 bits)
    --------------------------------------------------------------------
    x <= state_reg(63 downto 32);
    y <= state_reg(31 downto 0);

    --------------------------------------------------------------------
    -- z_bit and z_ext: for rounds >= 4
    --------------------------------------------------------------------
    process(round_cnt)
    begin
        if (round_cnt >= 4) then
            z_bit <= Z3(round_cnt - 4);
        else
            z_bit <= '0';
        end if;
    end process;

    z_ext <= (31 downto 1 => '0') & z_bit;  -- 32-bit vector, z in LSB

    --------------------------------------------------------------------
    -- Current round key k:
    --------------------------------------------------------------------
    k <= round_key(round_cnt) when round_cnt < 4 else
         c xor
         z_ext xor
         round_key(round_cnt-4) xor
         ((round_key(round_cnt-1) ror 3) xor
          round_key(round_cnt-3)) xor
         (((round_key(round_cnt-1) ror 3) xor
           round_key(round_cnt-3)) ror 1);

    --------------------------------------------------------------------
    -- SIMON round function:
    --------------------------------------------------------------------
    state_next <= ( ((x rol 1) and (x rol 8)) xor
                    (x rol 2) xor
                    y xor
                    k ) & x;

    --------------------------------------------------------------------
    -- Ciphertext output
    --------------------------------------------------------------------
    cipher_text <= state_reg when current_state=DONE;

end architecture SIMON_ENCRYPTION_arch;