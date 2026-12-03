-- Self-checking testbench for seg_display, seg7_dec and bin2bcd4 (behavioral is fine here).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.components.all;

entity tb_seg_display is end tb_seg_display;

architecture sim of tb_seg_display is
  constant RB : natural := 2;                      -- small refresh bit: s toggles every 4 clocks
  signal clk   : std_logic := '0';
  signal reset : std_logic := '1';
  signal value : std_logic_vector(3 downto 0) := (others => '0');
  signal bcd1, bcd2 : std_logic_vector(3 downto 0);
  signal seg   : std_logic_vector(6 downto 0);
  signal an    : std_logic_vector(7 downto 0);
  -- direct block checks
  signal dd    : std_logic_vector(3 downto 0) := (others => '0');
  signal dy    : std_logic_vector(6 downto 0);
  signal btens : std_logic;
  signal bones : std_logic_vector(3 downto 0);
  signal errors : integer := 0;
  signal done  : boolean := false;

  -- active-low segment pattern (CG..CA) for digit n
  function expect(n : integer) return std_logic_vector is
  begin
    case n is
      when 0 => return "1000000";  when 1 => return "1111001";
      when 2 => return "0100100";  when 3 => return "0110000";
      when 4 => return "0011001";  when 5 => return "0010010";
      when 6 => return "0000010";  when 7 => return "1111000";
      when 8 => return "0000000";  when 9 => return "0010000";
      when others => return "XXXXXXX";
    end case;
  end function;

  function decode(p : std_logic_vector(6 downto 0)) return integer is
  begin
    for n in 0 to 9 loop
      if p = expect(n) then return n; end if;
    end loop;
    return -1;
  end function;
begin
  clk <= not clk after 5 ns when not done else '0';

  dut : seg_display generic map (REFRESH_BIT => RB)
        port map (clk => clk, reset => reset, value => value, bcd1 => bcd1, bcd2 => bcd2,
                  seg => seg, an => an);
  u_dec : seg7_dec  port map (d => dd, y => dy);
  u_b2b : bin2bcd4  port map (b => dd, tens => btens, ones => bones);

  process
    variable e : integer := 0;
    variable seen0, seen1 : boolean;
    variable exp_t, exp_o, got : integer;
    procedure fail(msg : string) is
    begin
      report "FAIL: " & msg severity error;
      e := e + 1;
    end procedure;
  begin
    wait for 22 ns; reset <= '0';

    -- exhaustive seg7_dec 0..9
    for n in 0 to 9 loop
      dd <= std_logic_vector(to_unsigned(n, 4)); wait for 1 ns;
      if dy /= expect(n) then fail("seg7_dec digit " & integer'image(n)); end if;
    end loop;
    -- exhaustive bin2bcd4 0..15
    for n in 0 to 15 loop
      dd <= std_logic_vector(to_unsigned(n, 4)); wait for 1 ns;
      if to_integer(unsigned(bones)) /= n mod 10 then fail("bin2bcd4 ones " & integer'image(n)); end if;
      if (btens = '1') /= (n >= 10) then fail("bin2bcd4 tens " & integer'image(n)); end if;
    end loop;

    -- seg_display sweep: sample every falling clock edge for 24 clocks (3 s-periods)
    for n in 0 to 15 loop
      value <= std_logic_vector(to_unsigned(n, 4));
      exp_t := n / 10;  exp_o := n mod 10;
      seen0 := false; seen1 := false;
      for k in 1 to 24 loop
        wait until falling_edge(clk);
        if an(3 downto 1) /= "111" or an(7 downto 5) /= "111" then fail("unused anode on, value " & integer'image(n)); end if;
        if an(0) = an(4) then fail("AN0/AN4 not complementary, value " & integer'image(n)); end if;
        got := decode(seg);
        if an(0) = '0' then
          seen0 := true;
          if got /= exp_o then fail("ones digit, value " & integer'image(n)); end if;
        elsif an(4) = '0' then
          seen1 := true;
          if got /= exp_t then fail("tens digit, value " & integer'image(n)); end if;
        end if;
        if to_integer(unsigned(bcd1)) /= exp_o then fail("bcd1, value " & integer'image(n)); end if;
        if to_integer(unsigned(bcd2)) /= exp_t then fail("bcd2, value " & integer'image(n)); end if;
      end loop;
      if not (seen0 and seen1) then fail("a digit phase never observed, value " & integer'image(n)); end if;
    end loop;

    if e = 0 then report "PASSED: tb_seg_display (seg7_dec 0..9, bin2bcd4 0..15, seg_display 0..15)";
    else report "FAILED: tb_seg_display, " & integer'image(e) & " error(s)" severity failure;
    end if;
    done <= true;
    wait;
  end process;
end sim;
