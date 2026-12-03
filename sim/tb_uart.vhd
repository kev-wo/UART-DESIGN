-- Self-checking testbench for the UART (behavioural testbench, structural DUT).
-- The testbench plays the microcontroller: it drives UART_Select / R/W' / ADDR / data bus.
--  1. reset values (SCSR = 0x80, IRQ = 0)
--  2. baud rate: measured TxD bit period for SEL = 000 (2608 clk) and SEL = 001 (5200 clk)
--  3. serial format of a transmitted byte (start, LSB first, stop) decoded on TxD
--  4. loopback TxD -> RxD: RDRF, RDR contents, RDRF cleared by reading RDR
--  5. double buffering: 2 bytes written back-to-back are both received
--  6. overrun error (OE) and its interrupt, cleared by reading SCSR
--  7. framing error (FE) with a bad stop bit
--  8. interrupt generator: IRQ = TIE.TDRE + RIE.(RDRF + OE)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_uart is
end tb_uart;

architecture sim of tb_uart is
  constant CLK_P : time := 10 ns;
  signal clk, reset : std_logic := '0';
  signal sel, rw    : std_logic := '0';
  signal addr       : std_logic_vector(1 downto 0) := "00";
  signal din, dout  : std_logic_vector(7 downto 0);
  signal irq, txd, rxd : std_logic;
  signal loopback   : std_logic := '1';
  signal tb_rxd     : std_logic := '1';
  signal done       : boolean := false;

  function hex(v : std_logic_vector(7 downto 0)) return string is
    constant H : string(1 to 16) := "0123456789ABCDEF";
  begin
    return "0x" & H(to_integer(unsigned(v(7 downto 4))) + 1) & H(to_integer(unsigned(v(3 downto 0))) + 1);
  end function;
begin
  dut : entity work.uart port map (clk => clk, reset => reset, sel => sel, rw => rw, addr => addr,
                                   din => din, dout => dout, irq => irq, rxd => rxd, txd => txd);
  rxd <= txd when loopback = '1' else tb_rxd;

  clk_gen : process
  begin
    while not done loop
      clk <= '0'; wait for CLK_P / 2; clk <= '1'; wait for CLK_P / 2;
    end loop;
    wait;
  end process;

  stim : process
    variable errors : integer := 0;
    procedure check (cond : boolean; msg : string) is
    begin
      if not cond then
        errors := errors + 1;
        report "CHECK FAILED: " & msg severity error;
      else
        report "ok: " & msg severity note;
      end if;
    end procedure;

    procedure cpu_write (a : std_logic_vector(1 downto 0); d : std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      sel <= '1'; rw <= '0'; addr <= a; din <= d;
      wait until falling_edge(clk);
      sel <= '0'; rw <= '1'; din <= (others => '0');
    end procedure;

    procedure cpu_read (a : std_logic_vector(1 downto 0); d : out std_logic_vector(7 downto 0)) is
    begin
      wait until falling_edge(clk);
      sel <= '1'; rw <= '1'; addr <= a;
      wait until rising_edge(clk);
      d := dout;                         -- value on the bus at the clock edge of the read
      wait until falling_edge(clk);
      sel <= '0';
    end procedure;

    procedure wait_cycles (n : integer) is
    begin
      for i in 1 to n loop wait until rising_edge(clk); end loop;
    end procedure;

    -- decode one frame on TxD: returns byte, bit period (cycles) and stop bit value
    procedure rx_frame (b : out std_logic_vector(7 downto 0); period : out integer; stop : out std_logic) is
      variable n  : integer := 0;
      variable tf : time;
    begin
      wait until txd = '0';                               -- start bit edge
      tf := now;
      wait until txd = '1';                               -- end of start bit (byte has b0 = 1)
      n := (now - tf) / CLK_P;
      period := n;
      wait for (n / 2) * CLK_P;                           -- move to centre of bit 0 (already 1 bit in)
      for i in 0 to 7 loop
        b(i) := txd;
        wait for n * CLK_P;
      end loop;
      stop := txd;
    end procedure;

    procedure drive_frame (b : std_logic_vector(7 downto 0); stopbit : std_logic; bitp : integer) is
    begin
      tb_rxd <= '0'; wait for bitp * CLK_P;
      for i in 0 to 7 loop tb_rxd <= b(i); wait for bitp * CLK_P; end loop;
      tb_rxd <= stopbit; wait for bitp * CLK_P;
      tb_rxd <= '1'; wait for 2 * bitp * CLK_P;
    end procedure;

    variable r : std_logic_vector(7 downto 0);
    variable p : integer;
    variable s : std_logic;
    variable t0 : time;
  begin
    din <= (others => '0');
    reset <= '1'; wait_cycles(3); wait until falling_edge(clk); reset <= '0';

    -- 1. reset values
    cpu_read("01", r);
    check(r = x"80", "SCSR after reset = 0x80 (TDRE=1), got " & hex(r));
    check(irq = '0', "IRQ = 0 after reset");

    -- 2./3. SEL = 000 (38400 baud), send 0x80 so that the start bit is followed by a '0' run
    -- of exactly 1 bit only when b0 = 1: use 0x4D ('M' = 0100_1101, b0 = 1)
    cpu_write("10", x"00");
    cpu_write("00", x"4D");
    rx_frame(r, p, s);
    check(p = 2608, "bit period at SEL=000 is 2608 clocks (38344 baud), got " & integer'image(p));
    check(r = x"4D", "TxD frame carries 0x4D, LSB first, got " & hex(r));
    check(s = '1', "stop bit = 1");

    -- 4. loopback reception
    wait until irq = '1' or rising_edge(clk);
    wait_cycles(3000);
    cpu_read("01", r);
    check(r(6) = '1', "RDRF = 1 after the byte came back through RxD, SCSR = " & hex(r));
    cpu_read("00", r);
    check(r = x"4D", "RDR = 0x4D, got " & hex(r));
    cpu_read("01", r);
    check(r = x"80", "RDRF cleared by reading RDR, SCSR = " & hex(r));

    -- 5. double buffering: write a 2nd byte as soon as TDRE returns to 1
    cpu_write("00", x"A3");
    loop cpu_read("01", r); exit when r(7) = '1'; end loop;     -- TDR moved into TSR
    cpu_write("00", x"0D");
    loop cpu_read("01", r); exit when r(6) = '1'; end loop;
    cpu_read("00", r);
    check(r = x"A3", "first back-to-back byte 0xA3 received, got " & hex(r));
    loop cpu_read("01", r); exit when r(6) = '1'; end loop;
    cpu_read("00", r);
    check(r = x"0D", "second back-to-back byte 0x0D received, got " & hex(r));

    -- 8a. transmit interrupt: TIE = 1 and TDRE = 1 -> IRQ
    wait_cycles(30000);
    cpu_write("10", x"80");
    wait_cycles(1);
    check(irq = '1', "IRQ = 1 with TIE = 1 and TDRE = 1");
    cpu_write("00", x"31");                                      -- writing TDR clears TDRE
    check(irq = '0', "IRQ drops right after TDR is written (TDRE = 0)");
    cpu_write("10", x"40");                                      -- TIE = 0, RIE = 1
    -- 8b. receive interrupt
    t0 := now;
    wait until irq = '1' for 1 ms;
    check(irq = '1', "IRQ = 1 from RIE.RDRF after the byte is received");
    cpu_read("00", r);
    check(r = x"31", "RDR = 0x31, got " & hex(r));
    wait_cycles(1);
    check(irq = '0', "IRQ cleared after reading RDR");

    -- 6. overrun: send 2 bytes and do not read the first one
    cpu_write("00", x"11");
    loop cpu_read("01", r); exit when r(7) = '1'; end loop;
    cpu_write("00", x"22");
    loop cpu_read("01", r); exit when r(1) = '1'; end loop;
    check(r(6) = '1' and r(1) = '1', "OE = 1 when a 2nd byte arrives with RDRF = 1, SCSR = " & hex(r));
    check(irq = '1', "IRQ = 1 (RIE.(RDRF+OE))");
    cpu_read("01", r);
    check(r(1) = '0', "OE cleared by reading SCSR");
    cpu_read("00", r);
    check(r = x"11", "RDR kept the first byte 0x11 (2nd byte lost), got " & hex(r));

    -- 7. framing error: drive RxD from the testbench with a 0 stop bit
    wait_cycles(30000);
    loopback <= '0';
    drive_frame(x"5A", '0', 2608);
    cpu_read("01", r);
    check(r(0) = '1' and r(6) = '0', "FE = 1 and RDRF = 0 after a frame with stop bit = 0, SCSR = " & hex(r));
    cpu_read("01", r);
    check(r(0) = '0', "FE cleared by reading SCSR");
    drive_frame(x"C3", '1', 2608);                               -- a good frame afterwards
    cpu_read("01", r);
    check(r(6) = '1', "good frame after a framing error sets RDRF");
    cpu_read("00", r);
    check(r = x"C3", "RDR = 0xC3, got " & hex(r));

    -- false start: a 1-sample glitch on RxD must not start a reception
    tb_rxd <= '0'; wait for 1000 ns; tb_rxd <= '1';
    wait_cycles(30000);
    cpu_read("01", r);
    check(r(6) = '0' and r(0) = '0', "short glitch on RxD rejected (false start), SCSR = " & hex(r));

    -- 2b. SEL = 001 -> 19200 baud: bit period 2 x 325 x 8 = 5200 clocks
    loopback <= '1';
    cpu_write("10", x"01");
    wait_cycles(10000);
    cpu_write("00", x"4D");
    rx_frame(r, p, s);
    check(p = 5200, "bit period at SEL=001 is 5200 clocks (19231 baud), got " & integer'image(p));
    check(r = x"4D", "byte at 19200 baud = 0x4D, got " & hex(r));
    loop cpu_read("01", r); exit when r(6) = '1'; end loop;
    cpu_read("00", r);
    check(r = x"4D", "loopback at 19200 baud, got " & hex(r));

    -- SCCR read-back
    cpu_read("10", r);
    check(r = x"01", "SCCR reads back 0x01, got " & hex(r));

    if errors = 0 then
      report "*** tb_uart PASSED ***" severity note;
    else
      report "*** tb_uart FAILED: " & integer'image(errors) & " errors ***" severity error;
    end if;
    done <= true;
    wait;
  end process;
end sim;
