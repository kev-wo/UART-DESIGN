-- Programmable baud-rate generator (structural), project section 5.4 / table 2.
-- A 15-bit counter runs on the 100 MHz GClock. When it reaches DIV(SEL)-1 it is cleared
-- (terminal count tc) and the BClkx8 flip-flop toggles, so BClkx8 = 100 MHz / (2 x DIV).
-- No divided clock is used as a clock: every flip-flop runs on GClock, and the rest of the
-- UART uses one-cycle ENABLE strobes:
--   en_x8   = tc . bclkx8'            (one strobe per BClkx8 period = rising edge of BClkx8)
--   en_bclk = en_x8 . (c3 = 111)      (one strobe every 8 BClkx8 periods = BClk)
--   bclk    = c3(2)                   (BClk square wave, for observation only)
--     SEL  : 000   001   010   011    100    101    110     111
--     baud : 38400 19200 9600  4800   2400   1200   600     300
--     DIV  : 163   325   651   1302   2604   5208   10417   20833
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity baud_gen is
  port (
    clk, reset : in  std_logic;
    sel        : in  std_logic_vector(2 downto 0);   -- SCCR SEL[2:0]
    bclkx8     : out std_logic;                      -- 8 x baud square wave
    bclk       : out std_logic;                      -- baud square wave
    en_x8      : out std_logic;                      -- 1-cycle strobe at 8 x baud
    en_bclk    : out std_logic                       -- 1-cycle strobe at baud
  );
end baud_gen;

architecture struct of baud_gen is
  type div_array is array (0 to 7) of std_logic_vector(14 downto 0);
  -- DIV - 1 for each SEL code (constants, i.e. wiring to '0' / '1')
  constant DIVM1 : div_array := (
    "000000010100010",   -- 162   (38400)
    "000000101000100",   -- 324   (19200)
    "000001010001010",   -- 650   ( 9600)
    "000010100010101",   -- 1301  ( 4800)
    "000101000101011",   -- 2603  ( 2400)
    "001010001010111",   -- 5207  ( 1200)
    "010100010110000",   -- 10416 (  600)
    "101000101100000");  -- 20832 (  300)
  signal cnt, lim : std_logic_vector(14 downto 0);
  signal tc, x8, nx8, dx8, ex8, eb : std_logic;
  signal c3 : std_logic_vector(2 downto 0);
begin
  -- divisor selection: one 8-to-1 multiplexer per bit, data inputs are the constants above
  g_lim : for i in 0 to 14 generate
    signal dv : std_logic_vector(7 downto 0);
  begin
    g_k : for k in 0 to 7 generate
      dv(k) <= DIVM1(k)(i);
    end generate;
    m : mux8_1 port map (d => dv, s => sel, y => lim(i));
  end generate;

  -- divide counter: counts every clock, cleared on terminal count
  u_cnt : counterN generic map (N => 15)
          port map (clk => clk, reset => reset, en => '1', clr => tc, inc => '1', q => cnt);
  u_tc  : compeqN generic map (N => 15) port map (a => cnt, b => lim, eq => tc);

  -- BClkx8 toggle flip-flop: d = bclkx8 xor tc
  u_dx8 : xor2   port map (a => x8, b => tc, y => dx8);
  u_x8  : dff_en port map (clk => clk, reset => reset, en => '1', d => dx8, q => x8);
  u_nx8 : inv    port map (a => x8, y => nx8);
  u_ex8 : and2   port map (a => tc, b => nx8, y => ex8);        -- rising edge of BClkx8

  -- divide-by-8: 3-bit counter advanced by each en_x8 strobe
  u_c3  : counterN generic map (N => 3)
          port map (clk => clk, reset => reset, en => ex8, clr => '0', inc => '1', q => c3);
  u_eb  : and4 port map (a => ex8, b => c3(2), c => c3(1), d => c3(0), y => eb);

  bclkx8  <= x8;
  bclk    <= c3(2);
  en_x8   <= ex8;
  en_bclk <= eb;
end struct;
