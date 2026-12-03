-- UART transmitter (structural): TDR, TSR, bit counter, TDRE flag and transmitter control FSM.
-- Frame: start bit (0), 8 data bits LSB first, 1 stop bit (1)   [8N1]
--
-- Control FSM (state bits q1 q0, Gray coded; all transitions on GClock, qualified by en_bclk):
--   IDLE  = 00 : if TDRE = 0 : loadTSR (TSR <- TDR & '1'), setTDRE, clrBct     -> SYNCH
--   SYNCH = 01 : wait for a BClk strobe, then start (TSR(0) <- 0 = start bit)   -> TDATA
--   TDATA = 11 : on each BClk strobe shift TSR right ('1' fill), inc bct;
--                when bct = 8 the stop bit has just been shifted out             -> IDLE
--   (10 unused -> IDLE)
-- Next-state equations (k = en_bclk . bct8):
--   D1 = q1'.q0.en_bclk + q1.q0.k'
--   D0 = q1'.q0 + q0.k' + q1'.TDRE'
-- TDRE (preset to 1 = empty):  TDRE+ = wrTDR'.(loadTSR + TDRE)
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity uart_tx is
  port (
    clk, reset : in  std_logic;
    en_bclk    : in  std_logic;                      -- baud strobe from baud_gen
    wr_tdr     : in  std_logic;                      -- address decoder: TDR <- DATA_BUS
    din        : in  std_logic_vector(7 downto 0);   -- data bus
    tdre       : out std_logic;                      -- Transmit Data Register Empty
    txd        : out std_logic                       -- serial output
  );
end uart_tx;

architecture struct of uart_tx is
  signal q1, q0, nq1, nq0, d1, d0 : std_logic;
  signal idle, synch, tdata       : std_logic;
  signal k, nk, ntdre, i_tdre     : std_logic;
  signal p1a, p1b, p0a, p0b, p0c  : std_logic;
  signal load, start, shift, sh_ld, en0, d0t, a0, tdre_or, nwr, dtdre : std_logic;
  signal tdr                      : std_logic_vector(7 downto 0);
  signal tsr                      : std_logic_vector(8 downto 0);
  signal bct                      : std_logic_vector(3 downto 0);
begin
  ---------------------------------------------------------------- control path
  u_nq1 : inv port map (a => q1, y => nq1);
  u_nq0 : inv port map (a => q0, y => nq0);
  u_nk  : inv port map (a => k,  y => nk);
  u_ntd : inv port map (a => i_tdre, y => ntdre);

  u_k   : and2 port map (a => en_bclk, b => bct(3), y => k);      -- bct = 8 (bct <= 9)

  -- D1 = q1'.q0.en_bclk + q1.q0.k'
  u_p1a : and3 port map (a => nq1, b => q0, c => en_bclk, y => p1a);
  u_p1b : and3 port map (a => q1,  b => q0, c => nk,      y => p1b);
  u_d1  : or2  port map (a => p1a, b => p1b, y => d1);
  -- D0 = q1'.q0 + q0.k' + q1'.TDRE'
  u_p0a : and2 port map (a => nq1, b => q0,    y => p0a);
  u_p0b : and2 port map (a => q0,  b => nk,    y => p0b);
  u_p0c : and2 port map (a => nq1, b => ntdre, y => p0c);
  u_d0  : or3  port map (a => p0a, b => p0b, c => p0c, y => d0);

  ff1 : dff_en port map (clk => clk, reset => reset, en => '1', d => d1, q => q1);
  ff0 : dff_en port map (clk => clk, reset => reset, en => '1', d => d0, q => q0);

  -- state decode and control signals
  u_idle  : and2 port map (a => nq1, b => nq0, y => idle);
  u_synch : and2 port map (a => nq1, b => q0,  y => synch);
  u_tdata : and2 port map (a => q1,  b => q0,  y => tdata);
  u_load  : and2 port map (a => idle,  b => ntdre,   y => load);    -- loadTSR = setTDRE
  u_start : and2 port map (a => synch, b => en_bclk, y => start);
  u_shift : and2 port map (a => tdata, b => en_bclk, y => shift);   -- also incBct

  ---------------------------------------------------------------- datapath
  -- TDR: loaded from the data bus by the CPU
  u_tdr : regN generic map (N => 8)
          port map (clk => clk, reset => reset, en => wr_tdr, d => din, q => tdr);

  -- TDRE flag (preset = empty):  TDRE+ = wrTDR'.(loadTSR + TDRE)
  u_nwr  : inv  port map (a => wr_tdr, y => nwr);
  u_tor  : or2  port map (a => load, b => i_tdre, y => tdre_or);
  u_dtd  : and2 port map (a => nwr, b => tdre_or, y => dtdre);
  u_tdre : dff_en_p port map (clk => clk, reset => reset, en => '1', d => dtdre, q => i_tdre);

  -- TSR(8..0): bit 0 drives TxD. Preset to all ones (idle line high).
  --   load : TSR <- TDR(7..0) & '1'      start : TSR(0) <- '0'
  --   shift: TSR <- '1' & TSR(8..1)
  u_shl : or2 port map (a => shift, b => load, y => sh_ld);
  -- bit 0: en = load + start + shift ; d = load + shift.TSR(1)
  u_en0 : or2  port map (a => sh_ld, b => start, y => en0);
  u_a0  : and2 port map (a => shift, b => tsr(1), y => a0);
  u_d0t : or2  port map (a => load, b => a0, y => d0t);
  ff_t0 : dff_en_p port map (clk => clk, reset => reset, en => en0, d => d0t, q => tsr(0));
  -- bits 1..7: d = load ? TDR(i-1) : TSR(i+1)
  g_tsr : for i in 1 to 7 generate
    signal dt : std_logic;
  begin
    m  : mux2_1   port map (a => tsr(i+1), b => tdr(i-1), s => load, y => dt);
    ff : dff_en_p port map (clk => clk, reset => reset, en => sh_ld, d => dt, q => tsr(i));
  end generate;
  -- bit 8: d = load ? TDR(7) : '1'
  g_t8 : block
    signal dt : std_logic;
  begin
    m  : mux2_1   port map (a => '1', b => tdr(7), s => load, y => dt);
    ff : dff_en_p port map (clk => clk, reset => reset, en => sh_ld, d => dt, q => tsr(8));
  end block;

  -- bit counter: cleared while IDLE, incremented on every shift
  u_bct : counter4 port map (clk => clk, reset => reset, en => '1', clr => idle, inc => shift, q => bct);

  tdre <= i_tdre;
  txd  <= tsr(0);
end struct;
