library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity PRESENT_ENCRYPTION is
    port(
        clk, RST, start : in  std_logic; --RST async
        plain_text               : in  std_logic_vector(63 downto 0); -- Size 64 bits
        input_key                : in  std_logic_vector(79 downto 0); -- Size 80 bits
        cipher_text              : out std_logic_vector(63 downto 0) -- 64 bits
    );
end entity;

architecture PRESENT_ENCRYPTION_arch of PRESENT_ENCRYPTION is

    -- Components
    component Sbox_Func is
        port(
            XORed_nipple : in  std_logic_vector(3 downto 0);
            Sbox_nipple  : out std_logic_vector(3 downto 0)
        );
    end component;

    component PLayer_Func is
        port (
            Sboxed_state : in  std_logic_vector(63 downto 0);
            next_state   : out std_logic_vector(63 downto 0)
        );
    end component;

    -- FSM
    type FSM_state is (IDLE, LOAD, ROUND, DONE);
    signal current_state, next_FSM_state : FSM_state;

    -- Datapath registers
    signal state_reg   : std_logic_vector(63 downto 0) := (others => '0');
    signal key_reg     : std_logic_vector(79 downto 0) := (others => '0');
    signal round_cnt   : std_logic_vector(4 downto 0)  := (others => '0'); -- 1..31

    -- Round combinational signals
    signal round_key      : std_logic_vector(63 downto 0); -- input for XOR
    signal XORed_state    : std_logic_vector(63 downto 0); -- output after XOR
    signal Sboxed_state   : std_logic_vector(63 downto 0); -- output of Sbox_Func
    signal p_layer_state  : std_logic_vector(63 downto 0); -- output of P-layer
    signal state_next     : std_logic_vector(63 downto 0); -- next round state

    -- Key schedule combinational signals
    signal key_rot        : std_logic_vector(79 downto 0);
    signal key_after_sbox : std_logic_vector(79 downto 0);
    signal key_next       : std_logic_vector(79 downto 0);
    signal key_msb_sboxed : std_logic_vector(3 downto 0);

begin
    --------------------------------------------------------------------
    -- 1) Combinational FSM next-state logic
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
                -- After loading plaintext & key, go to ROUND
                next_FSM_state <= ROUND;

            when ROUND =>
                if (round_cnt = "11111") then -- 31 in decimal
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
    -- 2) Clocked registers (state_reg, key_reg, round_cnt, current_state)
    --------------------------------------------------------------------
    process(clk, RST)
    begin
        if (RST = '1') then -- active high RST
            current_state <= IDLE;
            state_reg     <= (others => '0'); --fill with zeros
            key_reg       <= (others => '0'); --fill with zeros
            round_cnt     <= "00000";
        elsif (clk'event AND clk='1') then
            current_state <= next_FSM_state;

            case current_state is
                when IDLE =>
                    if (start = '1') then
                        state_reg <= plain_text;
                        key_reg   <= input_key;
                        round_cnt <= "00001";  -- round 1
                    end if;

                when LOAD =>
                    -- First round result will be captured in ROUND state
                    null;

                when ROUND =>
                    state_reg <= state_next;
                    key_reg   <= key_next;
                    if (round_cnt /= "11111") then -- if round-cnt is not equal to 11111
                        round_cnt <= std_logic_vector(unsigned(round_cnt) + 1);
                    end if;

                when DONE =>
                    -- Hold state_reg & key_reg
                    null;
            end case;
        end if;
    end process;

    --------------------------------------------------------------------
    -- 3) Round combinational datapath
    --------------------------------------------------------------------

    -- Round key = MSB 64 bits of key_reg
    round_key   <= key_reg(79 downto 16);

    -- AddRoundKey
    XORed_state <= state_reg xor round_key;

    -- 16 parallel S-boxes, one per nibble
    gen_sbox: for i in 0 to 15 generate
    begin
        SB_INST : Sbox_Func
            port map (
                XORed_nipple => XORed_state(4*i+3 downto 4*i),
                Sbox_nipple  => Sboxed_state(4*i+3 downto 4*i)
            );
    end generate;

    -- P-layer
    P_LAYER_INST : PLayer_Func
        port map (
            Sboxed_state => Sboxed_state,
            next_state   => p_layer_state
        );

    state_next <= p_layer_state;

    --------------------------------------------------------------------
    -- 4) Key schedule combinational logic
    --------------------------------------------------------------------

    -- Rotate left by 61 bits: K'(79..0) = K(18..0) & K(79..19)
    key_rot <= key_reg(18 downto 0) & key_reg(79 downto 19);

    -- S-box on MSB nibble of key
    KEY_SBOX_INST : Sbox_Func
        port map (
            XORed_nipple => key_rot(79 downto 76),
            Sbox_nipple  => key_msb_sboxed
        );

    key_after_sbox <= key_msb_sboxed & key_rot(75 downto 0);

    -- XOR round counter into bits [19:15]
    key_next <= key_after_sbox(79 downto 20) &
                (key_after_sbox(19 downto 15) xor round_cnt) &
                key_after_sbox(14 downto 0);

    --------------------------------------------------------------------
    -- 5) Ciphertext output: final AddRoundKey with K32 in DONE state
    --------------------------------------------------------------------
    cipher_text <= (state_reg xor key_reg(79 downto 16)) when current_state = DONE
                   else (others => '0');

end architecture;
