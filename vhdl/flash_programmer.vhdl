library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Import the auto-generated package
use work.firmware_pkg.all;

entity flash_programmer is
    port (
        clock      : in  std_logic;
        nReset     : in  std_logic;
        nButton    : in  std_logic;
        -- SPI ports here
        spiClk   : out std_logic;
        spiNCs   : out std_logic;
        spiSiIo0 : out std_logic;
        spiSoIo1 : in  std_logic;
        spiIo2   : out std_logic;
        spiIo3   : out std_logic;

        -- LED Matrix
        colSelect  : out std_logic_vector( 3 downto 0 );
        nRedLeds   : out std_logic_vector( 9 downto 0 );
        nGreenLeds : out std_logic_vector( 9 downto 0 );
        nBlueLeds  : out std_logic_vector( 9 downto 0 )
    );
end entity;

architecture rtl of flash_programmer is

    -- =================================================================
    -- Signals for the SPI Serializer
    -- =================================================================
    signal tx_byte      : std_logic_vector(7 downto 0);
    signal rx_byte      : std_logic_vector(7 downto 0);
    signal spi_start    : std_logic := '0';
    signal spi_busy     : std_logic := '0';
    
    signal shift_reg_tx : std_logic_vector(7 downto 0);
    signal shift_reg_rx : std_logic_vector(7 downto 0);
    signal bit_counter  : integer range 0 to 7 := 7;

    type spi_state_type is (IDLE, SCK_HIGH, SCK_LOW);
    signal spi_state : spi_state_type := IDLE;
    
    -- =================================================================
    -- Signals for the Command FSM
    -- =================================================================
    type fsm_state_type is (
        IDLE, CHECK_BOUNDARY, START_PROG, SEND_WREN, 
        SEND_ERASE_CMD, SEND_PROG_CMD, SEND_PROG_DATA, 
        POLL_WIP, DONE,
        START_VERIFY, SEND_READ_CMD, READ_VERIFY_DATA, 
        VERIFY_DONE, VERIFY_ERROR
    );
    signal fsm_state    : fsm_state_type := IDLE;
    signal return_state : fsm_state_type := IDLE;
    
    signal step_counter : integer range 0 to 7 := 0;

    signal flash_addr  : unsigned(23 downto 0) := (others => '0');
    signal page_offset : integer range 0 to 255 := 0;
    signal rom_index   : integer range 0 to FIRMWARE_LENGTH := 0;
    signal embedded_rom : rom_array := FIRMWARE_DATA;

    signal s_button, s_reset  : std_logic;
    signal s_dividedClockTick : std_logic;
    signal s_buttonPressed    : std_logic;

begin

    colSelect <= X"0";         -- we use column 0
    nRedLeds(9 downto 2)   <= (others => '1');  
    nRedLeds(0)            <= '1';  
    nBlueLeds              <= (others => '1'); 
    nGreenLeds(9 downto 2) <= (others => '1'); 

    s_button  <= not(nButton); -- the buttons are active low
    s_reset   <= not(nReset);  -- the user reset button is active low

    -- first we instantiate the debounce counter
  divider1 : entity work.genClockDiv(hello)
    generic map ( clockFrequency => 74250000, -- we use the 74.25MHz clock
                  tickFrequency => 1000)      -- we use a scanning of 1 kHz
    port map ( clock => clock,
               reset => s_reset,
               tick  => s_dividedClockTick );

  -- here is the edgedetection placed
  isPressed : entity work.edgeDetector(hello)
    port map ( clock       => clock,
               reset       => s_reset,
               enable      => s_dividedClockTick,
               inputValue  => s_button,
               risingEdge  => s_buttonPressed,
               fallingEdge => open );

    spiSiIo0 <= shift_reg_tx(7); 
    
    -- Tie Write Protect and Hold pins HIGH to enable standard SPI operations
    spiIo2 <= '1';
    spiIo3 <= '1';

    -- =================================================================
    -- PROCESS 1: The SPI Serializer (Hardware Layer)
    -- SPI Mode 0: Data is setup on falling edge, sampled on rising edge.
    -- =================================================================
    process(clock)
    begin
        if rising_edge(clock) then
            if nReset = '0' then
                spi_state <= IDLE;
                spi_busy  <= '0';
                spiClk    <= '0';
                shift_reg_tx <= (others => '0');
            else
                case spi_state is
                    when IDLE =>
                        spiClk <= '0';
                        if spi_start = '1' then
                            shift_reg_tx <= tx_byte;
                            bit_counter  <= 7;
                            spi_busy     <= '1';
                            spi_state    <= SCK_HIGH;
                        else
                            spi_busy <= '0';
                        end if;

                    when SCK_HIGH =>
                        spiClk <= '1'; -- Flash chip samples MOSI here
                        -- We sample MISO here
                        shift_reg_rx <= shift_reg_rx(6 downto 0) & spiSoIo1;
                        spi_state    <= SCK_LOW;

                    when SCK_LOW =>
                        spiClk <= '0'; -- Flash chip updates its MISO here
                        if bit_counter = 0 then
                            rx_byte   <= shift_reg_rx;
                            spi_state <= IDLE; -- Byte complete
                        else
                            shift_reg_tx <= shift_reg_tx(6 downto 0) & '0'; -- Shift left
                            bit_counter  <= bit_counter - 1;
                            spi_state    <= SCK_HIGH;
                        end if;
                end case;
            end if;
        end if;
    end process;


    -- =================================================================
    -- PROCESS 2: The Command FSM (Application Layer)
    -- =================================================================
    process(clock)
    begin
        if rising_edge(clock) then
            if nReset = '0' then
                fsm_state <= IDLE;
                spiNCs  <= '1';
                spi_start <= '0';
                flash_addr <= (others => '0');
                rom_index <= 0;
                step_counter <= 0;
                nGreenLeds(0) <= '1';
                nGreenLeds(1) <= '1';
                nRedLeds(1) <= '1';
            else
                spi_start <= '0'; -- Auto-clear trigger

                case fsm_state is
                    
                    when IDLE =>
                        spiNCs <= '1';
                        if s_buttonPressed = '1' then
                            fsm_state <= CHECK_BOUNDARY;
                        end if;

                    -- 1. Check for 4KB Sector Boundary
                    when CHECK_BOUNDARY =>
                        step_counter <= 0;
                        if flash_addr(11 downto 0) = x"000" then
                            -- Needs Erase: Call WREN, then return to Erase
                            return_state <= SEND_ERASE_CMD;
                            fsm_state    <= SEND_WREN;
                        else
                            -- Erase not needed: Jump to program sequence
                            fsm_state    <= START_PROG;
                        end if;

                    when START_PROG =>
                        return_state <= SEND_PROG_CMD;
                        fsm_state    <= SEND_WREN;
                        step_counter <= 0;

                    -- Reusable Write Enable (0x06)
                    when SEND_WREN =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                spiNCs <= '0'; tx_byte <= x"06"; spi_start <= '1'; 
                                step_counter <= 1;
                            else
                                spiNCs <= '1'; 
                                fsm_state <= return_state; -- Jump to Erase or Prog
                                step_counter <= 0;
                            end if;
                        end if;

                    -- 2. Send Erase Command (0x20 + 3 Address Bytes)
                    when SEND_ERASE_CMD =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                spiNCs <= '0'; tx_byte <= x"20"; spi_start <= '1'; step_counter <= 1;
                            elsif step_counter = 1 then
                                tx_byte <= std_logic_vector(flash_addr(23 downto 16)); spi_start <= '1'; step_counter <= 2;
                            elsif step_counter = 2 then
                                tx_byte <= std_logic_vector(flash_addr(15 downto 8)); spi_start <= '1'; step_counter <= 3;
                            elsif step_counter = 3 then
                                tx_byte <= std_logic_vector(flash_addr(7 downto 0)); spi_start <= '1'; step_counter <= 4;
                            else
                                spiNCs <= '1';
                                return_state <= START_PROG; -- Proceed to Program after Erase is polled
                                fsm_state    <= POLL_WIP;
                                step_counter <= 0;
                            end if;
                        end if;

                    -- 3. Send Page Program Command (0x02 + 3 Address Bytes)
                    when SEND_PROG_CMD =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                spiNCs <= '0'; tx_byte <= x"02"; spi_start <= '1'; step_counter <= 1;
                            elsif step_counter = 1 then
                                tx_byte <= std_logic_vector(flash_addr(23 downto 16)); spi_start <= '1'; step_counter <= 2;
                            elsif step_counter = 2 then
                                tx_byte <= std_logic_vector(flash_addr(15 downto 8)); spi_start <= '1'; step_counter <= 3;
                            elsif step_counter = 3 then
                                tx_byte <= std_logic_vector(flash_addr(7 downto 0)); spi_start <= '1'; step_counter <= 4;
                            else
                                page_offset <= 0;
                                fsm_state <= SEND_PROG_DATA;
                                step_counter <= 0;
                            end if;
                        end if;

                    -- 4. Stream Data Block
                    when SEND_PROG_DATA =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                tx_byte <= embedded_rom(rom_index); spi_start <= '1'; 
                                step_counter <= 1;
                            else
                                if rom_index = FIRMWARE_LENGTH - 1 or page_offset = 255 then
                                    -- End of Page or End of Firmware
                                    spiNCs <= '1';
                                    flash_addr <= flash_addr + page_offset + 1;
                                    rom_index  <= rom_index + 1;
                                    
                                    if rom_index = FIRMWARE_LENGTH - 1 then
                                        return_state <= DONE;
                                    else
                                        return_state <= CHECK_BOUNDARY;
                                    end if;
                                    
                                    fsm_state <= POLL_WIP;
                                    step_counter <= 0;
                                else
                                    -- Loop to next byte
                                    page_offset <= page_offset + 1;
                                    rom_index   <= rom_index + 1;
                                    step_counter <= 0; 
                                end if;
                            end if;
                        end if;

                    -- Reusable Status Polling (0x05)
                    when POLL_WIP =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                spiNCs <= '0'; tx_byte <= x"05"; spi_start <= '1'; 
                                step_counter <= 1;
                            elsif step_counter = 1 then
                                tx_byte <= x"00"; spi_start <= '1'; -- Clock in the first status byte
                                step_counter <= 2;
                            else
                                if rx_byte(0) = '1' then
                                    tx_byte <= x"00"; spi_start <= '1'; -- Still busy, clock in another byte
                                else
                                    spiNCs <= '1'; 
                                    fsm_state <= return_state; -- Flash is ready
                                    step_counter <= 0;
                                end if;
                            end if;
                        end if;

                    when DONE =>
                        -- Upload complete. 
                        nGreenLeds(0) <= '0';
                        fsm_state <= START_VERIFY;

                    when START_VERIFY =>
                        flash_addr <= (others => '0'); -- Reset to start of flash
                        rom_index <= 0;                -- Reset ROM pointer
                        step_counter <= 0;
                        fsm_state <= SEND_READ_CMD;

                    -- 5. Send Read Data Command (0x03 + 3 Address Bytes)
                    when SEND_READ_CMD =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                spiNCs <= '0'; tx_byte <= x"03"; spi_start <= '1'; step_counter <= 1;
                            elsif step_counter = 1 then
                                tx_byte <= std_logic_vector(flash_addr(23 downto 16)); spi_start <= '1'; step_counter <= 2;
                            elsif step_counter = 2 then
                                tx_byte <= std_logic_vector(flash_addr(15 downto 8)); spi_start <= '1'; step_counter <= 3;
                            elsif step_counter = 3 then
                                tx_byte <= std_logic_vector(flash_addr(7 downto 0)); spi_start <= '1'; step_counter <= 4;
                            else
                                fsm_state <= READ_VERIFY_DATA;
                                step_counter <= 0;
                            end if;
                        end if;

                    -- 6. Continuous Read and Compare Loop
                    when READ_VERIFY_DATA =>
                        if spi_busy = '0' and spi_start = '0' then
                            if step_counter = 0 then
                                tx_byte <= x"00"; -- Send dummy byte to clock in MISO
                                spi_start <= '1';
                                step_counter <= 1;
                            else
                                -- Byte received. Compare it to the original array.
                                if rx_byte = embedded_rom(rom_index) then
                                    if rom_index = FIRMWARE_LENGTH - 1 then
                                        -- Successfully verified all bytes
                                        spiNCs <= '1';
                                        fsm_state <= VERIFY_DONE;
                                    else
                                        -- Match is good, loop to next byte
                                        rom_index <= rom_index + 1;
                                        step_counter <= 0; 
                                    end if;
                                else
                                    -- Mismatch detected! Abort and flag error.
                                    spiNCs <= '1';
                                    fsm_state <= VERIFY_ERROR;
                                end if;
                            end if;
                        end if;

                    -- 7. Final Result States
                    when VERIFY_DONE =>
                        nGreenLeds(1) <= '0'; -- Turn on Green LED for success
                        
                    when VERIFY_ERROR =>
                        nRedLeds(1) <= '0';   -- Turn on Red LED for failure


                end case;
            end if;
        end if;
    end process;

end architecture;