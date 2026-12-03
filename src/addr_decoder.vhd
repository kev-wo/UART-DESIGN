-- UART address decoder (structural), table 3. Active only while UART_Select = 1.
--   ADDR R/W'  action                    signal
--   00   1     DATA_BUS <- RDR           rd_rdr  = sel.rw.a1'.a0'
--   00   0     TDR <- DATA_BUS           wr_tdr  = sel.rw'.a1'.a0'
--   01   1     DATA_BUS <- SCSR          rd_scsr = sel.rw.a1'.a0
--   01   0     DATA_BUS <- Z (no action) -
--   1d   1     DATA_BUS <- SCCR          rd_sccr = sel.rw.a1
--   1d   0     SCCR <- DATA_BUS          wr_sccr = sel.rw'.a1
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity addr_decoder is
  port (
    sel, rw : in  std_logic;                         -- UART_Select, R/W' (1 = read)
    addr    : in  std_logic_vector(1 downto 0);
    rd_rdr, wr_tdr, rd_scsr, rd_sccr, wr_sccr : out std_logic
  );
end addr_decoder;

architecture struct of addr_decoder is
  signal na1, na0, nrw, rd, wr : std_logic;
begin
  u_na1 : inv  port map (a => addr(1), y => na1);
  u_na0 : inv  port map (a => addr(0), y => na0);
  u_nrw : inv  port map (a => rw, y => nrw);
  u_rd  : and2 port map (a => sel, b => rw,  y => rd);          -- read cycle
  u_wr  : and2 port map (a => sel, b => nrw, y => wr);          -- write cycle
  u_rrdr : and3 port map (a => rd, b => na1, c => na0,     y => rd_rdr);
  u_wtdr : and3 port map (a => wr, b => na1, c => na0,     y => wr_tdr);
  u_rscs : and3 port map (a => rd, b => na1, c => addr(0), y => rd_scsr);
  u_rscc : and2 port map (a => rd, b => addr(1),           y => rd_sccr);
  u_wscc : and2 port map (a => wr, b => addr(1),           y => wr_sccr);
end struct;
