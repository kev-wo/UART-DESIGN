-- Two-digit decimal display of the 4-bit traffic-light counter on the Nexys A7 7-segment bank
-- (bonus, project 6.2.3 / 7.2).  Digits are time-multiplexed: AN0 = ones, AN4 = tens.
--   refresh counter : free-running (REFRESH_BIT+1)-bit counter, s = q(REFRESH_BIT)
--                     f_refresh = 100 MHz / 2^(REFRESH_BIT+1)  (bit 16 -> ~763 Hz)
--   bin2bcd4        : value -> tens (1 bit), ones (4 bits);  bcd1 = ones, bcd2 = "000" & tens
--   mux2_4          : digit = ones when s = 0, tens when s = 1
--   seg7_dec        : digit -> CA..CG (active low, seg(0) = CA)
--   anodes (active low): an(0) = s  (on while s = 0),  an(4) = s'  (on while s = 1),
--                        all other anodes = '1' (off).  The tens digit is shown even if 0.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity seg_display is
  generic (REFRESH_BIT : natural := 16);
  port (
    clk, reset : in  std_logic;
    value      : in  std_logic_vector(3 downto 0);
    bcd1       : out std_logic_vector(3 downto 0);
    bcd2       : out std_logic_vector(3 downto 0);
    seg        : out std_logic_vector(6 downto 0);
    an         : out std_logic_vector(7 downto 0)
  );
end seg_display;

architecture struct of seg_display is
  signal rq       : std_logic_vector(REFRESH_BIT downto 0);
  signal s, ns    : std_logic;
  signal tens     : std_logic;
  signal ones     : std_logic_vector(3 downto 0);
  signal tens_b   : std_logic_vector(3 downto 0);
  signal digit    : std_logic_vector(3 downto 0);
begin
  u_ref : counterN generic map (N => REFRESH_BIT + 1)
          port map (clk => clk, reset => reset, en => '1', clr => '0', inc => '1', q => rq);
  s <= rq(REFRESH_BIT);                                   -- wiring
  u_ns : inv port map (a => s, y => ns);

  u_bcd : bin2bcd4 port map (b => value, tens => tens, ones => ones);
  tens_b <= "000" & tens;                                 -- wiring
  bcd1 <= ones;
  bcd2 <= tens_b;

  u_mux : mux2_4 port map (a => ones, b => tens_b, s => s, y => digit);
  u_dec : seg7_dec port map (d => digit, y => seg);

  an(0)          <= s;                                    -- ones digit on while s = 0
  an(4)          <= ns;                                   -- tens digit on while s = 1
  an(3 downto 1) <= "111";
  an(7 downto 5) <= "111";
end struct;
