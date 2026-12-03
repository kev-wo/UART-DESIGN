-- Interrupt generator (structural), section 5.5:
--   IRQ = TIE.TDRE + RIE.(RDRF + OE)
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity irq_gen is
  port (tie, rie, tdre, rdrf, oe : in std_logic; irq : out std_logic);
end irq_gen;

architecture struct of irq_gen is
  signal tx_i, rx_src, rx_i : std_logic;
begin
  u_tx  : and2 port map (a => tie, b => tdre, y => tx_i);        -- transmitter interrupt
  u_src : or2  port map (a => rdrf, b => oe, y => rx_src);
  u_rx  : and2 port map (a => rie, b => rx_src, y => rx_i);      -- receiver interrupt
  u_irq : or2  port map (a => tx_i, b => rx_i, y => irq);
end struct;
