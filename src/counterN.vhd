-- N-bit up counter with synchronous clear, count enable and global enable (structural).
-- Generic-width version of counter4: N enabled D flip-flops + a half-adder incrementer.
--   en  : global enable (clock-enable strobe, e.g. BClkx8 tick); tie to '1' to run every clock
--   clr : clear to 0 at the next enabled edge (has priority over inc)
--   inc : count up at the next enabled edge (holds when clr = inc = '0')
--   d(i) = sum(i).clr'        ce = en.(clr + inc)
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity counterN is
  generic (N : positive := 8);
  port (
    clk, reset   : in  std_logic;
    en, clr, inc : in  std_logic;
    q            : out std_logic_vector(N-1 downto 0)
  );
end counterN;

architecture struct of counterN is
  signal qi, sum, d : std_logic_vector(N-1 downto 0);
  signal cy         : std_logic_vector(N downto 0);
  signal nclr, ci, ce : std_logic;
begin
  cy(0) <= '1';                                           -- +1 enters as the first carry-in
  g : for i in 0 to N-1 generate
    ha   : half_adder port map (a => qi(i), b => cy(i), s => sum(i), co => cy(i+1));
    u_d  : and2       port map (a => sum(i), b => nclr, y => d(i));      -- clear forces 0
    u_ff : dff_en     port map (clk => clk, reset => reset, en => ce, d => d(i), q => qi(i));
  end generate;

  u_nclr : inv  port map (a => clr, y => nclr);
  u_ci   : or2  port map (a => clr, b => inc, y => ci);
  u_ce   : and2 port map (a => en,  b => ci,  y => ce);    -- load only when clearing or counting
  q <= qi;
end struct;
