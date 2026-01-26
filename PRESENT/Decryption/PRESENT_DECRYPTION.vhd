library IEEE;
use IEEE.std_logic_1164.all;
use IEEE.numeric_std.all;

entity PRESENT_DECRYPTION is
port(
	clk, RST, start : in  std_logic; --RST async
	cipher_text : in std_logic_vector(63 downto 0); -- 64 bits
	input_key : in  std_logic_vector(79 downto 0); -- Size 80 bits
	plain_text : out  std_logic_vector(63 downto 0) -- Size 64 bits
	);
end entity PRESENT_DECRYPTION;
architecture PRESENT_DECRYPTION_arch of PRESENT_DECRYPTION is
	-- Components
	component Inv_Sbox_Func is
	port(
	sbox_nipple : in std_logic_vector(3 downto 0);
	XORed_nipple : out std_logic_vector(3 downto 0)
	);
	end component Inv_Sbox_Func;
	
	component Inv_PLayer_Func is
	port(
	next_state : in std_Logic_vector(63 downto 0);
	Sboxed_state : out std_logic_vector(63 downto 0)
	);
	end component Inv_PLayer_Func;
	
	component Sbox_Func is
	port(
		XORed_nipple : in std_logic_vector(3 downto 0);
		Sbox_nipple : out std_logic_vector(3 downto 0)
	);
	end component Sbox_Func;
	
	-- FSM
    type FSM_state is (IDLE, LOAD,FIND_UPDATED_KEY, ROUND, DONE);
    signal current_state, next_FSM_state : FSM_state;
	 
	 -- Datapath registers
    signal state_reg   : std_logic_vector(63 downto 0) := (others => '0');
	 signal key_reg     : std_logic_vector(79 downto 0) := (others => '0');
    signal round_cnt   : std_logic_vector(4 downto 0)  := (others => '0'); -- 1..31
	 
	 -- Round combinational signals
    signal XORed_state    : std_logic_vector(63 downto 0); -- output after XOR
    signal Sboxed_state   : std_logic_vector(63 downto 0); -- output of Sbox_Func
    signal state_next     : std_logic_vector(63 downto 0); -- next round state

    -- Key schedule combinational signals
	 type key_array_t is array (0 to 32) of std_logic_vector(63 downto 0);
	 signal round_keys : key_array_t;
	 signal key_cnt    :  std_logic_vector(4 downto 0)  := (others => '0');
	 signal key_next       : std_logic_vector(79 downto 0);
    signal key_rot        : std_logic_vector(79 downto 0);
    signal key_after_sbox : std_logic_vector(79 downto 0);
    signal key_msb_sboxed : std_logic_vector(3 downto 0);
begin
	--------------------------------------------------------------------
	-- 1) Combinational FSM next-state logic
   --------------------------------------------------------------------
	process(current_state,start,round_cnt,key_cnt)
	begin
			next_FSM_state <= current_state; -- default
			case current_state is
				when IDLE => 
					if (start='1') then
						next_FSM_state <= LOAD;
					else
						next_FSM_state <= IDLE;
					end if;
				when LOAD =>
                -- After loading key, go to FIND_UPDATED_KEY
					next_FSM_state <= FIND_UPDATED_KEY;
				when FIND_UPDATED_KEY =>
					if (key_cnt ="11111") then
						next_FSM_state <= ROUND;
					else
						next_FSM_state <= FIND_UPDATED_KEY;
					end if;
				when ROUND =>
					if (round_cnt = "11111") then -- 31 in decimal
                    next_FSM_state <= DONE;
                else
                    next_FSM_state <= ROUND;
                end if;
				when DONE =>
					if (start='0') then
						next_FSM_state <= IDLE;
					else
						next_FSM_state <= DONE;
					end if;
			end case;
	end process;
	-------------------------------------------------------------------------------
   -- 2) Clocked registers (state_reg, key_reg, round_cnt, key_cnt, current_state)
   -------------------------------------------------------------------------------
	process(clk,RST)
	begin
		if (RST='1') then
			current_state <= IDLE;
			state_reg     <= (others => '0'); --fill with zeros
			key_reg       <= (others => '0'); --fill with zeros
			round_cnt     <= "00000";
			key_cnt 		  <= "00000";
		elsif (clk'event AND clk='1') then
			current_state <= next_FSM_state;
			case current_state is
				when IDLE => 
					if (start = '1') then
						key_reg   <= input_key;
						key_cnt <= "00001"; -- first key round
					end if;
				when LOAD =>
           -- First key round result will be captured in FIND_UPDATED_KEY state
               null;
				when FIND_UPDATED_KEY =>
					if (key_cnt /="11111") then
						Round_keys(to_integer(unsigned(key_cnt))) <= key_reg(79 downto 16);
						key_reg <= key_next;
						key_cnt <= std_logic_vector(unsigned(key_cnt) + 1);
					else
						Round_keys(31) <= key_reg(79 downto 16);
						
						key_reg   <= key_next;  -- store K32
						state_reg <= cipher_text XOR key_next(79 downto 16); -- C xor K32
						round_cnt <= "00001";   -- start from round 1
					end if;
				when ROUND =>
					state_reg <= state_next;
					if (round_cnt /="11111") then -- if round-cnt is not equal to 11111
						round_cnt <= std_logic_vector(unsigned(round_cnt) + 1);
					end if;
				when DONE =>
					-- Hold state_reg & key_reg
					null;
            end case;
        end if;
	end process;
	 --------------------------------------------------------------------
    -- 3) finding the updated Key schedule combinational logic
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
                (key_after_sbox(19 downto 15) xor key_cnt) &
                key_after_sbox(14 downto 0);
	 
	 
    --------------------------------------------------------------------
    -- 4) Round combinational datapath
    --------------------------------------------------------------------
	
	-- Inverse PLayer
	IPL : Inv_PLayer_Func
		port map(
			next_state => state_reg,
			Sboxed_state => Sboxed_state
		);
	
	-- Inverse Sbox
	gen_Isbox: for i in 0 to 15 generate
    begin
        ISB_INST : Inv_Sbox_Func
				 port map (
					  sbox_nipple  => Sboxed_state(4*i+3 downto 4*i),
					  XORed_nipple => XORed_state(4*i+3 downto 4*i)
				 );
    end generate;
	 
	-- XOR
	state_next <= XORed_state XOR round_keys(32 - to_integer(unsigned(round_cnt)))
	when round_cnt > "00000" else (others => '0');
	
	--------------------------------------------------------------------
   -- 5) plaintext output: final AddRoundKey with K1 in DONE state
   --------------------------------------------------------------------
	plain_text <= state_reg when current_state = DONE
              else (others => '0');
	end architecture;