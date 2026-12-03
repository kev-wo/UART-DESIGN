-- Complete UART (structural), figure 3: registers RDR/TDR/SCCR/SCSR, transmitter, receiver,
-- baud-rate generator, address decoder and interrupt generator.
--   SCCR = TIE RIE - - - SEL2 SEL1 SEL0        (written by the CPU, reset = 0x00)
--   SCSR = TDRE RDRF 0 0 0 0 OE FE             (read only)
-- The data bus is split into din (CPU -> UART) and dout (UART -> CPU): tri-state buses do
-- not exist inside the FPGA fabric, so the "DATA_BUS <- reg" rows of table 3 become a read
-- multiplexer, and dout = 0x00 whenever no read is in progress (the "Z" row).
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity uart is
  port (
    clk, reset : in  std_logic;
    sel, rw    : in  std_logic;                      -- UART_Select, R/W' (1 = read)
    addr       : in  std_logic_vector(1 downto 0);
    din        : in  std_logic_vector(7 downto 0);   -- data bus, CPU -> UART
    dout       : out std_logic_vector(7 downto 0);   -- data bus, UART -> CPU
    irq        : out std_logic;
    rxd        : in  std_logic;
    txd        : out std_logic
  );
end uart;

architecture struct of uart is
  signal rd_rdr, wr_tdr, rd_scsr, rd_sccr, wr_sccr, rd : std_logic;
  signal en_x8, en_bclk, bclkx8, bclk : std_logic;
  signal tdre, rdrf, oe, fe           : std_logic;
  signal sccr, scsr, rdr              : std_logic_vector(7 downto 0);
begin
  u_dec : addr_decoder port map (sel => sel, rw => rw, addr => addr,
                                 rd_rdr => rd_rdr, wr_tdr => wr_tdr, rd_scsr => rd_scsr,
                                 rd_sccr => rd_sccr, wr_sccr => wr_sccr);

  -- SCCR control register
  u_sccr : regN generic map (N => 8)
           port map (clk => clk, reset => reset, en => wr_sccr, d => din, q => sccr);

  u_baud : baud_gen port map (clk => clk, reset => reset, sel => sccr(2 downto 0),
                              bclkx8 => bclkx8, bclk => bclk, en_x8 => en_x8, en_bclk => en_bclk);

  u_tx : uart_tx port map (clk => clk, reset => reset, en_bclk => en_bclk, wr_tdr => wr_tdr,
                           din => din, tdre => tdre, txd => txd);

  u_rx : uart_rx port map (clk => clk, reset => reset, en_x8 => en_x8, rd_rdr => rd_rdr,
                           rd_scsr => rd_scsr, rxd => rxd, rdr => rdr,
                           rdrf => rdrf, oe => oe, fe => fe);

  -- SCSR status register (combinational assembly of the flags)
  scsr <= tdre & rdrf & "0000" & oe & fe;

  u_irq : irq_gen port map (tie => sccr(7), rie => sccr(6), tdre => tdre,
                            rdrf => rdrf, oe => oe, irq => irq);

  -- read multiplexer: a0 picks RDR / SCSR, a1 picks SCCR; gated by (sel . rw)
  u_rd : and2 port map (a => sel, b => rw, y => rd);
  g_bus : for i in 0 to 7 generate
    signal m1, m2 : std_logic;
  begin
    mx1 : mux2_1 port map (a => rdr(i), b => scsr(i), s => addr(0), y => m1);
    mx2 : mux2_1 port map (a => m1,     b => sccr(i), s => addr(1), y => m2);
    g   : and2   port map (a => m2, b => rd, y => dout(i));
  end generate;
end struct;
