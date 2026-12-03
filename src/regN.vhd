-- N-bit parallel-load register (structural): N enabled D flip-flops sharing one load enable.
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity regN is
  generic (N : positive := 8);
  port (
    clk, reset, en : in  std_logic;
    d              : in  std_logic_vector(N-1 downto 0);
    q              : out std_logic_vector(N-1 downto 0)
  );
end regN;

architecture struct of regN is
begin
  g : for i in 0 to N-1 generate
    ff : dff_en port map (clk => clk, reset => reset, en => en, d => d(i), q => q(i));
  end generate;
end struct;
