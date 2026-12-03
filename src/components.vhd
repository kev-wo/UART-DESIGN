-- Component declarations for the whole design (compile this file first, after nothing else).
-- Every block uses the same single clock (GClock, 100 MHz) and the same single active-high
-- asynchronous reset (CPU_RESETN inverted once in top_level).
library ieee;
use ieee.std_logic_1164.all;

package components is
  ---------------------------------------------------------------------------------------------
  -- primitive gates (gates.vhd)
  ---------------------------------------------------------------------------------------------
  component inv   port (a : in std_logic; y : out std_logic); end component;
  component and2  port (a, b : in std_logic; y : out std_logic); end component;
  component and3  port (a, b, c : in std_logic; y : out std_logic); end component;
  component and4  port (a, b, c, d : in std_logic; y : out std_logic); end component;
  component or2   port (a, b : in std_logic; y : out std_logic); end component;
  component or3   port (a, b, c : in std_logic; y : out std_logic); end component;
  component or4   port (a, b, c, d : in std_logic; y : out std_logic); end component;
  component xor2  port (a, b : in std_logic; y : out std_logic); end component;
  component xnor2 port (a, b : in std_logic; y : out std_logic); end component;

  ---------------------------------------------------------------------------------------------
  -- storage (atomic)
  ---------------------------------------------------------------------------------------------
  component dff_en                                   -- reset -> '0'
    port (clk, reset, en, d : in std_logic; q : out std_logic);
  end component;
  component dff_en_p                                 -- reset -> '1'
    port (clk, reset, en, d : in std_logic; q : out std_logic);
  end component;

  ---------------------------------------------------------------------------------------------
  -- small modules
  ---------------------------------------------------------------------------------------------
  component half_adder
    port (a, b : in std_logic; s, co : out std_logic);
  end component;
  component mux2_1
    port (a, b, s : in std_logic; y : out std_logic);
  end component;
  component mux2_4
    port (a, b : in std_logic_vector(3 downto 0); s : in std_logic;
          y : out std_logic_vector(3 downto 0));
  end component;
  component mux8_1
    port (d : in std_logic_vector(7 downto 0); s : in std_logic_vector(2 downto 0);
          y : out std_logic);
  end component;
  component comp1
    port (a, b : in std_logic; eq, gt : out std_logic);
  end component;
  component comp4
    port (a, b : in std_logic_vector(3 downto 0); eq : out std_logic);
  end component;
  component comp_ge4
    port (a, b : in std_logic_vector(3 downto 0); ge : out std_logic);
  end component;
  component compeqN
    generic (N : positive);
    port (a, b : in std_logic_vector(N-1 downto 0); eq : out std_logic);
  end component;
  component counter4
    port (clk, reset, en, clr, inc : in std_logic; q : out std_logic_vector(3 downto 0));
  end component;
  component counterN
    generic (N : positive);
    port (clk, reset, en, clr, inc : in std_logic; q : out std_logic_vector(N-1 downto 0));
  end component;
  component regN
    generic (N : positive);
    port (clk, reset, en : in std_logic; d : in std_logic_vector(N-1 downto 0);
          q : out std_logic_vector(N-1 downto 0));
  end component;

  ---------------------------------------------------------------------------------------------
  -- display (bonus)
  ---------------------------------------------------------------------------------------------
  component bin2bcd4
    port (b : in std_logic_vector(3 downto 0); tens : out std_logic;
          ones : out std_logic_vector(3 downto 0));
  end component;
  component seg7_dec
    port (d : in std_logic_vector(3 downto 0); y : out std_logic_vector(6 downto 0));
  end component;
  component seg_display
    generic (REFRESH_BIT : natural);
    port (clk, reset : in std_logic;
          value      : in  std_logic_vector(3 downto 0);  -- counter value, 0..15
          bcd1       : out std_logic_vector(3 downto 0);  -- ones digit (AN0)
          bcd2       : out std_logic_vector(3 downto 0);  -- tens digit (AN4)
          seg        : out std_logic_vector(6 downto 0);  -- CA..CG, active low, seg(0) = CA
          an         : out std_logic_vector(7 downto 0)); -- active low, only AN0 / AN4 used
  end component;

  ---------------------------------------------------------------------------------------------
  -- traffic light controller (Lab 3, modified)
  ---------------------------------------------------------------------------------------------
  component clk_div
    generic (DIV_1HZ, DIV_100HZ, DIV_SCAN : positive);
    port (clk, reset : in std_logic; tick_1hz, tick_100hz, tick_scan : out std_logic);
  end component;
  component debouncer
    port (clk, reset, tick_100hz, din : in std_logic; dout : out std_logic);
  end component;
  component fsm_controller
    port (clk, reset, en, x, c, t : in std_logic;
          state : out std_logic_vector(1 downto 0);
          mstl, sstl : out std_logic_vector(2 downto 0);
          sel_ss, ms_clr, ms_inc, ss_clr, ss_inc, tm_clr, tm_inc : out std_logic);
  end component;
  component traffic_light
    port (clk, reset, tick_1hz, tick_100hz, sscs : in std_logic;
          sw_green, sw_yellow : in  std_logic_vector(3 downto 0);
          state      : out std_logic_vector(1 downto 0);
          mstl, sstl : out std_logic_vector(2 downto 0);
          count      : out std_logic_vector(3 downto 0));
  end component;

  ---------------------------------------------------------------------------------------------
  -- UART
  ---------------------------------------------------------------------------------------------
  component baud_gen
    port (clk, reset : in std_logic;
          sel        : in  std_logic_vector(2 downto 0);
          bclkx8, bclk, en_x8, en_bclk : out std_logic);
  end component;
  component uart_tx
    port (clk, reset, en_bclk, wr_tdr : in std_logic;
          din        : in  std_logic_vector(7 downto 0);
          tdre, txd  : out std_logic);
  end component;
  component uart_rx
    port (clk, reset, en_x8, rd_rdr, rd_scsr, rxd : in std_logic;
          rdr              : out std_logic_vector(7 downto 0);
          rdrf, oe, fe     : out std_logic);
  end component;
  component addr_decoder
    port (sel, rw : in std_logic; addr : in std_logic_vector(1 downto 0);
          rd_rdr, wr_tdr, rd_scsr, rd_sccr, wr_sccr : out std_logic);
  end component;
  component irq_gen
    port (tie, rie, tdre, rdrf, oe : in std_logic; irq : out std_logic);
  end component;
  component uart
    port (clk, reset : in std_logic;
          sel, rw    : in  std_logic;                       -- UART_Select, R/W' (1 = read)
          addr       : in  std_logic_vector(1 downto 0);
          din        : in  std_logic_vector(7 downto 0);    -- data bus, CPU -> UART
          dout       : out std_logic_vector(7 downto 0);    -- data bus, UART -> CPU
          irq        : out std_logic;
          rxd        : in  std_logic;
          txd        : out std_logic);
  end component;

  ---------------------------------------------------------------------------------------------
  -- UART FSM (simulated microcontroller)
  ---------------------------------------------------------------------------------------------
  component char_rom
    port (st : in std_logic_vector(1 downto 0); idx : in std_logic_vector(2 downto 0);
          invert : in std_logic; ch : out std_logic_vector(7 downto 0));
  end component;
  component uart_fsm
    port (clk, reset : in std_logic;
          tl_state   : in  std_logic_vector(1 downto 0);    -- traffic-light state information
          irq        : in  std_logic;
          data_in    : in  std_logic_vector(7 downto 0);    -- from UART dout
          sel, rw    : out std_logic;
          addr       : out std_logic_vector(1 downto 0);
          data_out   : out std_logic_vector(7 downto 0);    -- to UART din
          invert     : out std_logic);                      -- message-inversion flag (debug)
  end component;

  ---------------------------------------------------------------------------------------------
  -- system
  ---------------------------------------------------------------------------------------------
  component debuggable_tlc
    generic (DIV_1HZ, DIV_100HZ : positive; REFRESH_BIT : natural);
    port (GClock, GReset, SSCS, RxD : in std_logic;
          SW1, SW2   : in  std_logic_vector(3 downto 0);
          TxD        : out std_logic;
          MSTL, SSTL : out std_logic_vector(2 downto 0);
          BCD1, BCD2 : out std_logic_vector(3 downto 0);
          SEG        : out std_logic_vector(6 downto 0);
          AN         : out std_logic_vector(7 downto 0));
  end component;
end components;
