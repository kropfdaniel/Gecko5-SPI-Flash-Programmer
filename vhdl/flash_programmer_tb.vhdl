library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_flash_programmer is
    -- Testbench has no ports
end entity;

architecture sim of tb_flash_programmer is

    -- DUT Signals
    signal clock      : std_logic := '0';
    signal nReset   : std_logic := '0';
    signal nButton    : std_logic := '1';
    
    signal spiNCs : std_logic;
    signal spiClk  : std_logic;
    signal spiSiIo0 : std_logic;
    signal spiSoIo1 : std_logic := '0'; -- Tie MISO to '0' so WIP is always 0
    signal spiIo2 : std_logic;
    signal spiIo3 : std_logic;
    signal colSelect : std_logic_vector(3 downto 0);
    signal nRedLeds : std_logic_vector(9 downto 0);
    signal nGreenLeds : std_logic_vector(9 downto 0);
    signal nBlueLeds : std_logic_vector(9 downto 0);

    constant CLK_PERIOD : time := 20 ns; -- 50 MHz clock

begin

    -- Instantiate the Design Under Test (DUT)
    -- (Assumes your entity is named flash_programmer)
    dut: entity work.flash_programmer(rtl)
        port map (
            clock      => clock,
            nReset  => nReset,
            nButton    => nButton,
            spiNCs => spiNCs,
            spiClk  => spiClk,
            spiSiIo0 => spiSiIo0,
            spiSoIo1 => spiSoIo1,
            spiIo2 => spiIo2,
            spiIo3 => spiIo3,
            colSelect => colSelect,
            nRedLeds => nRedLeds,
            nGreenLeds => nGreenLeds,
            nBlueLeds => nBlueLeds     
        );

    -- Clock Generation Process
    clk_process : process
    begin
        clock <= '0';
        wait for CLK_PERIOD / 2;
        clock <= '1';
        wait for CLK_PERIOD / 2;
    end process;

    -- Stimulus Process
    stim_process : process
    begin
        -- 1. Initial State
        nReset <= '0';
        nButton   <= '1';
        wait for CLK_PERIOD * 10;
        
        -- 2. Release Reset
        nReset <= '1';
        wait for CLK_PERIOD * 10;
        
        -- 3. Trigger Flash Programming
        nButton <= '0';
        wait for CLK_PERIOD * 500000;
        nButton <= '1';
        
        -- 4. Let the simulation run
        -- The FSM will now loop through WREN, ERASE, and PROG.
        -- We wait a generous amount of time to let the SPI output stream.
        wait for 1 ms; 
        
        -- End simulation
        std.env.stop;
    end process;

end architecture;