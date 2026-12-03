-- UART FSM (structural): simulates the microcontroller attached to the UART (figure 9).
-- It works in INTERRUPT mode: the UART is only accessed after IRQ is asserted.
--   * after reset it configures the UART: SCCR <- 0x40 (TIE = 0, RIE = 1, SEL = 000: 38400 baud)
--   * at every change of the traffic-light state it sends the 6-byte debug message
--     ("Mg_Sr", "My_Sr", "Mr_Sg", "Mr_Sy" + CR): it enables the transmit interrupt
--     (SCCR <- 0xC0) and writes the next character into TDR on each TDRE interrupt, then
--     disables TIE again (SCCR <- 0x40) after the carriage return.
--   * on a receive interrupt (RDRF) it reads RDR and toggles the inversion flag: the
--     letters of the debug messages then change case ("mG_sR") and the current message is
--     sent again so the change is visible immediately.
--
-- Control path: 7-state ASM, state register q2 q1 q0 (preset to INIT = 111 on reset)
--   WAIT   = 000   wait for an interrupt or a state change
--   RDSR   = 100   read SCSR (interrupt service: find the source)
--   LDMSG  = 010   latch the state to report, idx <- 0, busy <- 1, SCCR <- 0xC0 (TIE on)
--   RDRX   = 110   read RDR, toggle inv, request a resend
--   WRTX   = 101   TDR <- char(prev, idx), idx <- idx + 1
--   TIEOFF = 011   SCCR <- 0x40 (TIE off), busy <- 0
--   INIT   = 111   SCCR <- 0x40
--   (001 unused -> WAIT)
-- Inputs: irq ; go = chg.busy' ; rdrf = data_in(6) ; tq = data_in(7).busy ; last = (idx = 5)
-- Next-state equations (from the ASM chart, see the map-entered-variable K-maps):
--   D2 = WAIT.irq + RDSR.(rdrf + tq)
--   D1 = WAIT.irq'.go + RDSR.rdrf + WRTX.last
--   D0 = RDSR.rdrf'.tq + WRTX.last
-- Moore outputs (bus cycle):
--   sel = q2 + q1          rw = q2.q0'          addr1 = q2'.q1 + q1.q0      addr0 = RDSR
library ieee;
use ieee.std_logic_1164.all;
use work.components.all;

entity uart_fsm is
  port (
    clk, reset : in  std_logic;
    tl_state   : in  std_logic_vector(1 downto 0);   -- traffic-light state information
    irq        : in  std_logic;
    data_in    : in  std_logic_vector(7 downto 0);   -- from UART dout
    sel, rw    : out std_logic;
    addr       : out std_logic_vector(1 downto 0);
    data_out   : out std_logic_vector(7 downto 0);   -- to UART din
    invert     : out std_logic                       -- message-inversion flag
  );
end uart_fsm;

architecture struct of uart_fsm is
  signal q2, q1, q0, nq2, nq1, nq0, d2, d1, d0 : std_logic;
  signal s_wait, s_rdsr, s_ldmsg, s_rdrx, s_wrtx, s_tieoff : std_logic;
  signal nirq, rdrf, nrdrf, tq, go, last, chg, nbusy : std_logic;
  signal t2a, t2b, rt, t1a, t1b, t0a, t0b : std_logic;
  signal a1a, a1b, i_addr1 : std_logic;
  signal prev, ch, sccr_w  : std_logic_vector(7 downto 0);
  signal prev2 : std_logic_vector(1 downto 0);
  signal idx   : std_logic_vector(2 downto 0);
  signal x1, x0, busy, rq, i_inv, d_busy, d_rq, d_inv, h_busy, h_rq, ntie, nld : std_logic;
begin
  ---------------------------------------------------------------- control path
  -- state register (preset to INIT = 111)
  ff2 : dff_en_p port map (clk => clk, reset => reset, en => '1', d => d2, q => q2);
  ff1 : dff_en_p port map (clk => clk, reset => reset, en => '1', d => d1, q => q1);
  ff0 : dff_en_p port map (clk => clk, reset => reset, en => '1', d => d0, q => q0);
  u_nq2 : inv port map (a => q2, y => nq2);
  u_nq1 : inv port map (a => q1, y => nq1);
  u_nq0 : inv port map (a => q0, y => nq0);

  -- state decoder (3-to-8, only the used lines)
  u_wait : and3 port map (a => nq2, b => nq1, c => nq0, y => s_wait);    -- 000
  u_rdsr : and3 port map (a => q2,  b => nq1, c => nq0, y => s_rdsr);    -- 100
  u_ldm  : and3 port map (a => nq2, b => q1,  c => nq0, y => s_ldmsg);   -- 010
  u_rdrx : and3 port map (a => q2,  b => q1,  c => nq0, y => s_rdrx);    -- 110
  u_wrtx : and3 port map (a => q2,  b => nq1, c => q0,  y => s_wrtx);    -- 101
  u_tieo : and3 port map (a => nq2, b => q1,  c => q0,  y => s_tieoff);  -- 011

  -- condition signals
  rdrf <= data_in(6);                                    -- SCSR.RDRF (valid in RDSR)
  u_nirq : inv  port map (a => irq,  y => nirq);
  u_nrf  : inv  port map (a => rdrf, y => nrdrf);
  u_tq   : and2 port map (a => data_in(7), b => busy, y => tq);   -- TDRE while a message is pending
  u_nbsy : inv  port map (a => busy, y => nbusy);
  u_go   : and2 port map (a => chg, b => nbusy, y => go);
  u_last : and2 port map (a => idx(2), b => idx(0), y => last);   -- idx = 5 (idx <= 6)

  -- D2 = WAIT.irq + RDSR.(rdrf + tq)
  u_t2a : and2 port map (a => s_wait, b => irq, y => t2a);
  u_rt  : or2  port map (a => rdrf, b => tq, y => rt);
  u_t2b : and2 port map (a => s_rdsr, b => rt, y => t2b);
  u_d2  : or2  port map (a => t2a, b => t2b, y => d2);
  -- D1 = WAIT.irq'.go + RDSR.rdrf + WRTX.last
  u_t1a : and3 port map (a => s_wait, b => nirq, c => go, y => t1a);
  u_t1b : and2 port map (a => s_rdsr, b => rdrf, y => t1b);
  u_t0b : and2 port map (a => s_wrtx, b => last, y => t0b);        -- shared WRTX.last
  u_d1  : or3  port map (a => t1a, b => t1b, c => t0b, y => d1);
  -- D0 = RDSR.rdrf'.tq + WRTX.last
  u_t0a : and3 port map (a => s_rdsr, b => nrdrf, c => tq, y => t0a);
  u_d0  : or2  port map (a => t0a, b => t0b, y => d0);

  -- Moore outputs: bus cycle
  u_sel : or2  port map (a => q2, b => q1, y => sel);               -- every state but WAIT
  u_rw  : and2 port map (a => q2, b => nq0, y => rw);               -- RDSR, RDRX
  u_a1a : and2 port map (a => nq2, b => q1, y => a1a);              -- LDMSG, TIEOFF
  u_a1b : and2 port map (a => q1,  b => q0, y => a1b);              -- TIEOFF, INIT
  u_a1  : or2  port map (a => a1a, b => a1b, y => i_addr1);
  addr(1) <= i_addr1;
  addr(0) <= s_rdsr;

  ---------------------------------------------------------------- datapath
  -- state to report (latched at the start of a message)
  u_prev : regN generic map (N => 2)
           port map (clk => clk, reset => reset, en => s_ldmsg, d => tl_state, q => prev2);
  -- change detector: chg = (prev /= tl_state) + rq
  u_x1  : xor2 port map (a => prev2(1), b => tl_state(1), y => x1);
  u_x0  : xor2 port map (a => prev2(0), b => tl_state(0), y => x0);
  u_chg : or3  port map (a => x1, b => x0, c => rq, y => chg);

  -- character index: cleared in LDMSG, incremented in WRTX
  u_idx : counterN generic map (N => 3)
          port map (clk => clk, reset => reset, en => '1', clr => s_ldmsg, inc => s_wrtx, q => idx);

  -- busy (a message is being sent):  busy+ = LDMSG + busy.TIEOFF'
  u_ntie : inv  port map (a => s_tieoff, y => ntie);
  u_hb   : and2 port map (a => busy, b => ntie, y => h_busy);
  u_db   : or2  port map (a => s_ldmsg, b => h_busy, y => d_busy);
  ff_bsy : dff_en port map (clk => clk, reset => reset, en => '1', d => d_busy, q => busy);
  -- resend request (preset: print the first message after reset):  rq+ = RDRX + rq.LDMSG'
  u_nld  : inv  port map (a => s_ldmsg, y => nld);
  u_hrq  : and2 port map (a => rq, b => nld, y => h_rq);
  u_drq  : or2  port map (a => s_rdrx, b => h_rq, y => d_rq);
  ff_rq  : dff_en_p port map (clk => clk, reset => reset, en => '1', d => d_rq, q => rq);
  -- inversion flag (T flip-flop):  inv+ = inv xor RDRX
  u_dinv : xor2 port map (a => i_inv, b => s_rdrx, y => d_inv);
  ff_inv : dff_en port map (clk => clk, reset => reset, en => '1', d => d_inv, q => i_inv);

  -- message character
  u_rom : char_rom port map (st => prev2, idx => idx, invert => i_inv, ch => ch);

  -- data written to the UART: the character in WRTX, otherwise the SCCR word
  --   SCCR word = TIE RIE 0 0 0 SEL(2:0) = LDMSG 1 0 0 0 000
  sccr_w <= s_ldmsg & '1' & "000" & "000";
  g_do : for i in 0 to 7 generate
    m : mux2_1 port map (a => sccr_w(i), b => ch(i), s => s_wrtx, y => data_out(i));
  end generate;

  invert <= i_inv;
end struct;
