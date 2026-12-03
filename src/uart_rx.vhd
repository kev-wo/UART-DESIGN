-- UART receiver (structural): RxD synchroniser, RSR, RDR, sample counter ct1, bit counter
-- ct2, status flags RDRF / OE / FE and the receiver control FSM.
-- RxD is sampled 8 times per bit (en_x8 strobes). After the falling edge of the start bit
-- we wait 4 strobes (ct1 = 3) to reach the middle of the start bit, then every 8 strobes
-- (ct1 = 7) we sample the middle of each data bit and finally the stop bit (figure 4).
--
-- Control FSM (state bits q1 q0, Gray coded, register enabled by en_x8):
--   IDLE  = 00 : clr ct1, clr ct2.        RxD = 0                 -> START
--   START = 01 : RxD = 1 (false start)    clr ct1                 -> IDLE
--                ct1 = 3                  clr ct1                 -> RECV
--                otherwise                inc ct1                 -> START
--   RECV  = 11 : inc ct1 (3-bit, wraps 7 -> 0)
--                ct1 = 7 . ct2 /= 8       shift RSR, inc ct2      -> RECV
--                ct1 = 7 . ct2 = 8 (stop) -> IDLE and
--                     RDRF = 1            : setOE                 (byte lost)
--                     RDRF = 0 . RxD = 0  : setFE                 (bad stop bit)
--                     RDRF = 0 . RxD = 1  : loadRDR, setRDRF
--   (10 unused -> IDLE)
-- Next-state equations (m = c7.c8 = "stop-bit sample"):
--   D1 = q1'.q0.r'.c3 + q1.q0.m'
--   D0 = q1'.r'       + q1.q0.m'
-- Flags (CPU side, every GClock):  RDRF+ = loadRDR + RDRF.rdRDR'
--                                  OE+   = setOE   + OE.rdSCSR'     FE+ = setFE + FE.rdSCSR'
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity uart_rx is
  port (
    clk, reset : in  std_logic;
    en_x8      : in  std_logic;                      -- 8 x baud strobe from baud_gen
    rd_rdr     : in  std_logic;                      -- address decoder: CPU reads RDR
    rd_scsr    : in  std_logic;                      -- address decoder: CPU reads SCSR
    rxd        : in  std_logic;                      -- serial input (asynchronous)
    rdr        : out std_logic_vector(7 downto 0);   -- Receive Data Register
    rdrf       : out std_logic;                      -- Receive Data Register Full
    oe         : out std_logic;                      -- Overrun Error
    fe         : out std_logic                       -- Framing Error
  );
end uart_rx;

architecture struct of uart_rx is
  signal s0, r, nr                  : std_logic;
  signal q1, q0, nq1, nq0, d1, d0   : std_logic;
  signal idle, start, recv          : std_logic;
  signal c3, c7, c8, nc8, m, nm, nct12 : std_logic;
  signal p1a, p1b, p0a              : std_logic;
  signal clr1, rc3, src3            : std_logic;
  signal shift, stop, st_e, sh_e    : std_logic;
  signal set_oe, set_fe, ld_rdr     : std_logic;
  signal i_rdrf, i_oe, i_fe, nrdrf  : std_logic;
  signal n_rdrd, n_rdsc, h_rdrf, h_oe, h_fe, d_rdrf, d_oe, d_fe : std_logic;
  signal ct1                        : std_logic_vector(2 downto 0);
  signal ct2                        : std_logic_vector(3 downto 0);
  signal rsr, rsr_d                 : std_logic_vector(7 downto 0);
begin
  ---------------------------------------------------------------- RxD synchroniser (idle = 1)
  sync0 : dff_en_p port map (clk => clk, reset => reset, en => '1', d => rxd, q => s0);
  sync1 : dff_en_p port map (clk => clk, reset => reset, en => '1', d => s0,  q => r);
  u_nr  : inv port map (a => r, y => nr);

  ---------------------------------------------------------------- status of the counters
  u_nct12 : inv  port map (a => ct1(2), y => nct12);
  u_c3    : and3 port map (a => nct12,  b => ct1(1), c => ct1(0), y => c3);   -- ct1 = 3
  u_c7    : and3 port map (a => ct1(2), b => ct1(1), c => ct1(0), y => c7);   -- ct1 = 7
  c8 <= ct2(3);                                                              -- ct2 = 8 (ct2 <= 8)
  u_nc8   : inv  port map (a => c8, y => nc8);
  u_m     : and2 port map (a => c7, b => c8, y => m);
  u_nm    : inv  port map (a => m,  y => nm);

  ---------------------------------------------------------------- control path
  u_nq1 : inv port map (a => q1, y => nq1);
  u_nq0 : inv port map (a => q0, y => nq0);
  -- D1 = q1'.q0.r'.c3 + q1.q0.m'
  u_p1a : and4 port map (a => nq1, b => q0, c => nr, d => c3, y => p1a);
  u_p1b : and3 port map (a => q1,  b => q0, c => nm, y => p1b);
  u_d1  : or2  port map (a => p1a, b => p1b, y => d1);
  -- D0 = q1'.r' + q1.q0.m'
  u_p0a : and2 port map (a => nq1, b => nr, y => p0a);
  u_d0  : or2  port map (a => p0a, b => p1b, y => d0);

  ff1 : dff_en port map (clk => clk, reset => reset, en => en_x8, d => d1, q => q1);
  ff0 : dff_en port map (clk => clk, reset => reset, en => en_x8, d => d0, q => q0);

  u_idle  : and2 port map (a => nq1, b => nq0, y => idle);
  u_start : and2 port map (a => nq1, b => q0,  y => start);
  u_recv  : and2 port map (a => q1,  b => q0,  y => recv);

  -- ct1 control: clr = IDLE + START.(r + c3) ; inc = 1
  u_rc3  : or2  port map (a => r, b => c3, y => rc3);
  u_src3 : and2 port map (a => start, b => rc3, y => src3);
  u_clr1 : or2  port map (a => idle, b => src3, y => clr1);
  -- RSR shift / ct2 increment = RECV.c7.c8' ; stop-bit event = RECV.c7.c8
  u_shift : and3 port map (a => recv, b => c7, c => nc8, y => shift);
  u_stop  : and2 port map (a => recv, b => m, y => stop);

  ---------------------------------------------------------------- datapath
  u_ct1 : counterN generic map (N => 3)
          port map (clk => clk, reset => reset, en => en_x8, clr => clr1, inc => '1', q => ct1);
  u_ct2 : counter4
          port map (clk => clk, reset => reset, en => en_x8, clr => idle, inc => shift, q => ct2);

  -- RSR: shift right, new bit enters at the MSB (data arrives LSB first)
  u_she : and2 port map (a => en_x8, b => shift, y => sh_e);
  rsr_d <= r & rsr(7 downto 1);                                              -- wiring
  u_rsr : regN generic map (N => 8)
          port map (clk => clk, reset => reset, en => sh_e, d => rsr_d, q => rsr);

  -- stop-bit decisions (only on an en_x8 strobe)
  u_ste   : and2 port map (a => en_x8, b => stop, y => st_e);
  u_nrdrf : inv  port map (a => i_rdrf, y => nrdrf);
  u_soe   : and2 port map (a => st_e, b => i_rdrf, y => set_oe);
  u_sfe   : and3 port map (a => st_e, b => nrdrf, c => nr, y => set_fe);
  u_ldr   : and3 port map (a => st_e, b => nrdrf, c => r,  y => ld_rdr);     -- loadRDR = setRDRF

  u_rdr : regN generic map (N => 8)
          port map (clk => clk, reset => reset, en => ld_rdr, d => rsr, q => rdr);

  -- flags
  u_nrr  : inv  port map (a => rd_rdr,  y => n_rdrd);
  u_nrs  : inv  port map (a => rd_scsr, y => n_rdsc);
  u_hrf  : and2 port map (a => i_rdrf, b => n_rdrd, y => h_rdrf);
  u_drf  : or2  port map (a => ld_rdr, b => h_rdrf, y => d_rdrf);
  u_hoe  : and2 port map (a => i_oe, b => n_rdsc, y => h_oe);
  u_doe  : or2  port map (a => set_oe, b => h_oe, y => d_oe);
  u_hfe  : and2 port map (a => i_fe, b => n_rdsc, y => h_fe);
  u_dfe  : or2  port map (a => set_fe, b => h_fe, y => d_fe);
  ff_rdrf : dff_en port map (clk => clk, reset => reset, en => '1', d => d_rdrf, q => i_rdrf);
  ff_oe   : dff_en port map (clk => clk, reset => reset, en => '1', d => d_oe,   q => i_oe);
  ff_fe   : dff_en port map (clk => clk, reset => reset, en => '1', d => d_fe,   q => i_fe);

  rdrf <= i_rdrf;
  oe   <= i_oe;
  fe   <= i_fe;
end struct;
