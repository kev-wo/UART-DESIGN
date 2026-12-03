-- Clock divider (the only behavioural block). Produces one-clock-cycle enable strobes
-- instead of divided clocks, so every flip-flop in the design runs on GClock.
--   tick_1hz   : one strobe every DIV_1HZ   clock cycles (1 s of wall-clock time)
--   tick_100hz : one strobe every DIV_100HZ clock cycles (10 ms, debouncer sample rate)
--   tick_scan  : one strobe every DIV_SCAN   clock cycles (1 ms at 100 MHz, display digit scan)
-- Hardware: DIV_1HZ = clock frequency in Hz, DIV_100HZ = DIV_1HZ / 100
--           (100 MHz -> 100_000_000 / 1_000_000 ; 50 MHz -> 50_000_000 / 500_000).
-- Simulation: use small values (see tb_traffic_light.vhd).
library ieee;
use ieee.std_logic_1164.all;

entity clk_div is
  generic (
    DIV_1HZ   : positive := 100000000;
    DIV_100HZ : positive := 1000000;
    DIV_SCAN  : positive := 100000
  );
  port (
    clk, reset : in  std_logic;
    tick_1hz    : out std_logic;
    tick_100hz  : out std_logic;
    tick_scan   : out std_logic
  );
end clk_div;

architecture beh of clk_div is
  signal c1   : natural range 0 to DIV_1HZ - 1   := 0;
  signal c100 : natural range 0 to DIV_100HZ - 1 := 0;
  signal csc  : natural range 0 to DIV_SCAN - 1 := 0;
  signal t1, t100, tsc : std_logic := '0';
begin
  process (clk, reset)
  begin
    if reset = '1' then
      c1 <= 0;  c100 <= 0;  csc <= 0;
      t1 <= '0'; t100 <= '0'; tsc <= '0';
    elsif rising_edge(clk) then
      if c1 = DIV_1HZ - 1 then
        c1 <= 0;  t1 <= '1';
      else
        c1 <= c1 + 1;  t1 <= '0';
      end if;
      if c100 = DIV_100HZ - 1 then
        c100 <= 0;  t100 <= '1';
      else
        c100 <= c100 + 1;  t100 <= '0';
      end if;
      if csc = DIV_SCAN - 1 then
        csc <= 0;  tsc <= '1';
      else
        csc <= csc + 1;  tsc <= '0';
      end if;
    end if;
  end process;
  tick_1hz   <= t1;
  tick_100hz <= t100;
  tick_scan  <= tsc;
end beh;
