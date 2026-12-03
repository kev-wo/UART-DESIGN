-- Testbench for baud_gen: for every SEL code measures the period of the en_x8 and en_bclk
-- strobes and compares them with table 2:  T(en_x8) = 2.DIV clocks, T(en_bclk) = 16.DIV clocks.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_baud_gen is
end tb_baud_gen;

architecture sim of tb_baud_gen is
  constant CLK_P : time := 10 ns;
  type int_array is array (0 to 7) of integer;
  constant DIV  : int_array := (163, 325, 651, 1302, 2604, 5208, 10417, 20833);
  constant BAUD : int_array := (38400, 19200, 9600, 4800, 2400, 1200, 600, 300);
  signal clk, reset : std_logic := '0';
  signal sel : std_logic_vector(2 downto 0) := "000";
  signal bclkx8, bclk, en_x8, en_bclk : std_logic;
  signal done : boolean := false;
begin
  dut : entity work.baud_gen port map (clk => clk, reset => reset, sel => sel, bclkx8 => bclkx8,
                                       bclk => bclk, en_x8 => en_x8, en_bclk => en_bclk);
  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for CLK_P / 2; clk <= '1'; wait for CLK_P / 2;
    end loop;
    wait;
  end process;

  stim : process
    variable t1, t2 : time;
    variable px8, pb, errors : integer := 0;
    variable actual : real;
  begin
    for s in 0 to 7 loop
      reset <= '1'; sel <= std_logic_vector(to_unsigned(s, 3));
      wait for 3 * CLK_P; reset <= '0';
      -- en_x8 period
      wait until rising_edge(clk) and en_x8 = '1';  t1 := now;
      wait until rising_edge(clk) and en_x8 = '1';  t2 := now;
      px8 := (t2 - t1) / CLK_P;
      -- en_bclk period
      wait until rising_edge(clk) and en_bclk = '1'; t1 := now;
      wait until rising_edge(clk) and en_bclk = '1'; t2 := now;
      pb := (t2 - t1) / CLK_P;
      actual := 100.0e6 / real(pb);
      if px8 = 2 * DIV(s) and pb = 16 * DIV(s) then
        report "SEL=" & integer'image(s) & "  target " & integer'image(BAUD(s)) &
               "  BClkx8 period " & integer'image(px8) & "  BClk period " & integer'image(pb) &
               " clocks -> actual baud " & integer'image(integer(actual)) & "  ok";
      else
        errors := errors + 1;
        report "SEL=" & integer'image(s) & " wrong periods " & integer'image(px8) & " / " &
               integer'image(pb) severity error;
      end if;
    end loop;
    if errors = 0 then report "*** tb_baud_gen PASSED ***";
    else report "*** tb_baud_gen FAILED ***" severity error; end if;
    done <= true;
    wait;
  end process;
end sim;
