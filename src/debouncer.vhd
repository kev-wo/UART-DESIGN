-- Synchroniser + debouncer for the asynchronous car-sensor push button (structural).
-- Two flip-flops synchronise the input to GClock; four further flip-flops form a shift
-- register sampled at 100 Hz. The output is '1' only when all four samples are '1'
-- (button stable for 4 consecutive samples), so contact bounce shorter than that is ignored.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity debouncer is
  port (
    clk, reset : in  std_logic;
    tick_100hz  : in  std_logic;
    din         : in  std_logic;
    dout        : out std_logic
  );
end debouncer;

architecture struct of debouncer is
  signal s0, s1         : std_logic;                 -- synchroniser
  signal h0, h1, h2, h3 : std_logic;                 -- 100 Hz sample history
begin
  sync0 : dff_en port map (clk => clk, reset => reset, en => '1', d => din, q => s0);
  sync1 : dff_en port map (clk => clk, reset => reset, en => '1', d => s0,  q => s1);

  hist0 : dff_en port map (clk => clk, reset => reset, en => tick_100hz, d => s1, q => h0);
  hist1 : dff_en port map (clk => clk, reset => reset, en => tick_100hz, d => h0, q => h1);
  hist2 : dff_en port map (clk => clk, reset => reset, en => tick_100hz, d => h1, q => h2);
  hist3 : dff_en port map (clk => clk, reset => reset, en => tick_100hz, d => h2, q => h3);

  u_all : and4 port map (a => h0, b => h1, c => h2, d => h3, y => dout);
end struct;
