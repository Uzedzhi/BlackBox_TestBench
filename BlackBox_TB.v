`include "BlackBox_h.v"

module transceiver #(
    parameter WIDTH = -1
)(
    input               clock,
    input               reset,
    input               rx,
    input               tval,
    input  [WIDTH-1:0]  tdata,

    output              rval,
    output [WIDTH-1:0]  rdata,
    output              tx,
    output              busy
);
    assign tx = 1;
endmodule

module BlackBox_TB();
// ---------------Initialize clock---------------
    reg  clock;
    initial begin
        clock = 0;
    end

    always begin
        #10;
        clock <= ~clock;
    end
// ----------------------------------------------

// ----------Instantiate Testing Module----------
    // inputs
    reg reset;
    reg rx;
    reg tval;
    reg [`WIDTH - 1:0] tdata;

    // output
    wire tx;
    wire rval;
    wire busy;
    wire [`WIDTH - 1:0] rdata;

    transceiver #(
        .WIDTH(`WIDTH)
    ) TB_transceiver (
        .clock(clock)   ,
        .reset(reset)   ,
        .rx(rx)         ,
        .tval(tval)     ,
        .tdata(tdata)   ,

        .rval(rval)     ,
        .rdata(rdata)   ,
        .tx(tx)         ,
        .busy(busy)
    );

    // Waveform Dump
    initial begin
        $dumpfile("simulation.vcd");
        $dumpvars(0, BlackBox_TB);
    end
// ----------------------------------------------

    integer AllCorrect = 1;
    reg [`WIDTH - 1:0] RandomArray [`NUM_OF_RANDOM_TESTS + `NUM_OF_MANUAL_TESTS - 1:0];
    initial begin: Tests
        integer NumOfAllTests;
        integer file_ptr;
        integer Dump;
        integer Seed;
        integer IfSeed;
        integer i, j, k;

// ----------Запись в массив тестируемых значений значений-----------
    // инициализация указателя на файл
        file_ptr = $fopen(`TESTING_FILE_NAME, "r");
        `sassert(file_ptr, "не удалось открыть файл");

    // Заполнение массива ручными значениями
        for (i = 0; i < `NUM_OF_MANUAL_TESTS; i++) begin
            Dump = $fscanf(file_ptr, "%d\n", RandomArray[i]);
            `sassert(Dump, "неправильный формат файла. На отдельных строках элементы массива");
        end
    
    NumOfAllTests = `NUM_OF_MANUAL_TESTS + `NUM_OF_RANDOM_TESTS;

    // Заполнение рандомными элементами
        IfSeed = $value$plusargs("seed=%d", Seed);
        for (i = 0; i < `NUM_OF_RANDOM_TESTS; i = i + 1) begin
            RandomArray[i + `NUM_OF_MANUAL_TESTS] = `RANDOM_VALUE(IfSeed, Seed, 2 ** `WIDTH);
        end
// ------------------------------------------------------------------

        rx      <= 0;
        tval    <= 0;
        
        // сброс модуля в начальное состояние
        reset = 1;
        repeat (2) @(posedge clock);
        reset = 0;

        @(posedge clock);
// -----------------Прием Данных(с перерывом и без перерыва)-----------------
        for (i = 0; i < NumOfAllTests * 2; i = i + 1) begin
            // k = index in array
            k = i % NumOfAllTests;
            
            // giving new data to rx
            rx <= 1;

            for (j = 0; j < `WIDTH; j = j + 1) begin
                // if busy not set then mistake
                #1 `DISPLAY_ERROR(busy === 1, ("%c[1;31m[ОШИБКА]%c[0m в процессе приема данных флаг busy должен быть выставлен!", `ESC, `ESC));

                // (любая попытка запустить передачу данных выставлением tval игнорируется)
                tval    <= `RANDOM_VALUE(IfSeed, Seed, 2);
                tdata   <= `RANDOM_VALUE(IfSeed, Seed, 2);

                // on new posedge giving another bit
                @(posedge clock);
                rx <= RandomArray[k][j];

                // if rval is set then mistake
                #1 `DISPLAY_ERROR(rval === 0, ("%c[1;31m[ОШИБКА]%c[0m в процессе приема данных флаг rval должен быть 0!", `ESC, `ESC));
                
                // если модуль не занят передачей данных через tx, то на tx дублируется rx
                `DISPLAY_ERROR(rx === tx,     ("%c[1;31m[ОШИБКА]%c[0m если модуль не занят передачей данных через tx, то на tx должно дублироваться rx", `ESC, `ESC));
            end
            
            // first half of the tests with waiting in-between, second half - with no waiting
            @(posedge clock); #1;
            
            // finished giving data, checking if rval is set and rdata has correct value
            `DISPLAY_ERROR(rval === 1 & rdata === RandomArray[k],
                             ("%c[1;31m[ОШИБКА]%c[0m после приема данных произошла ошибка", `ESC, `ESC));
            `DISPLAY_ERROR(rval === 1, 
                             ("\tфлаг rval должен быть выставлен в 1"));
            `DISPLAY_ERROR(rdata === RandomArray[k], 
                             ("\trdata имеет неправильное значение! rdata: %d != data: %d", rdata, RandomArray[k]));
        
            if (i < NumOfAllTests) begin
                rx <= 0;
                repeat (2) begin
                    #1 `DISPLAY_ERROR(busy === 0, 
                                     ("%c[1;31m[ОШИБКА]%c[0m флаг busy в перерыве должен быть выставлен в 0", `ESC, `ESC));
                    @(posedge clock);
                end
            end
        end
// --------------------------------------------------------------------------

// --------------------Передача Данных(с перерывом и без---------------------
        @(posedge clock);
        for (i = 0; i < NumOfAllTests * 2; i = i + 1) begin
            
            // k = index in array
            k = i % NumOfAllTests;
            
            // giving new data to tdata and signalling to tval
            tval    <= 1;
            tdata   <= RandomArray[k];

            // checking tx and busy are set after posedge
            @(posedge clock); #1;
            `DISPLAY_ERROR(tx   === 1, ("%c[1;31m[ОШИБКА]%c[0m в самом начале передачи данных tx должен быть 1!",   `ESC, `ESC));
            `DISPLAY_ERROR(busy === 1, ("%c[1;31m[ОШИБКА]%c[0m в самом начале передачи данных busy должен быть 1!", `ESC, `ESC));

            for (j = 0; j < `WIDTH; j = j + 1) begin
                // любая попытка запустить передачу данных выставлением tval игнорируется
                tval    <= `RANDOM_VALUE(IfSeed, Seed, 2);
                tdata   <= `RANDOM_VALUE(IfSeed, Seed, 2);

                // любые данные приходящие на rx пока модуль занят передачей данных - игнорируются
                rx    <= `RANDOM_VALUE(IfSeed, Seed, 2);

                // on new posedge checking busy and tx
                @(posedge clock); #1;
                `DISPLAY_ERROR(busy === 1,                 ("%c[1;31m[ОШИБКА]%c[0m в процессе подачи данных флаг busy должен быть 1!", `ESC, `ESC));
                `DISPLAY_ERROR(tx   === RandomArray[k][j], ("%c[1;31m[ОШИБКА]%c[0m в процессе подачи данных %d бит(%d) не соответствует биту %b!", `ESC, `ESC, j, tx, RandomArray[k]));

                // если прием данных сработал - то ошибка
                `DISPLAY_ERROR(rval === 0, ("%c[1;31m[ОШИБКА]%c[0m любые данные приходящие на rx пока модуль занят передачей данных - игнорируются", `ESC, `ESC));
            end
            
            // first half of the tests with waiting in-between, second half - with no waiting
            @(posedge clock);
            if (i < NumOfAllTests) begin
                tval <= 0;
                repeat (2) begin
                    @(posedge clock); #1;
                    `DISPLAY_ERROR(tx === rx, 
                             ("\tфлаг tx должен быть равным rx после остановки передачи"));
                    `DISPLAY_ERROR(busy === 0, 
                             ("\tфлаг busy должен вернуться в 0 после остановки передачи"));
                end
            end
        end
// -------------------------------------------------------------------------

// -------------------Коллизии-------------------
    // если модуль не занят передачей данных через tx, то на tx дублируется rx
        repeat (`NUM_OF_RANDOM_TESTS) begin
            @(posedge clock); 
            rx <= `RANDOM_VALUE(IfSeed, Seed, 2); 
            #1;

            `DISPLAY_ERROR(rx === tx,     ("%c[1;31m[ОШИБКА]%c[0m если модуль не занят передачей данных через tx, то на tx должно дублироваться rx", `ESC, `ESC));
        end

    // При одновременном приходе на rx стартового бита и выставления признака tval
    // приоритетным считается начало приёма данных
        @(posedge clock);
        rx      <= 0;
        tval    <= 0;

        repeat (`WIDTH - 1) begin
            @(posedge clock);
            rx      <= 1;
            tval    <= 1;
            #1;
            `DISPLAY_ERROR(busy === 1 & tx === rx, ("%c[1;31m[ОШИБКА]%c[0m в случае одновременного rx, tval выбирается прием - busy должен поменяться сразу и tx === rx", `ESC, `ESC));
        end
// ----------------------------------------------

        if (AllCorrect) begin
            $display("%c[1;32mВсе тесты пройдены успешно!%c[0m", `ESC, `ESC);
        end
        $finish;
    end

endmodule