`define WIDTH 8
`define NUM_OF_RANDOM_TESTS 20
`define NUM_OF_MANUAL_TESTS 22
`define ESC 'h1b
`define TESTING_FILE_NAME "manual_tests"
`define RANDOM_VALUE(IF_SEED, SEED, MOD) \
    IF_SEED ?   $random(SEED)  % MOD :\
                $random        % MOD;

`define sassert(condition, message) \
    if (!(condition)) begin \
        $display("%c[1;31m[ОШИБКА]%c[0m на времени %d:", `ESC, `ESC, $time); \
        $display("\t%s", message);\
        $finish; \
    end

`define DISPLAY_ERROR(condition, message) \
    if (!(condition)) begin \
        $display message;\
        AllCorrect = 0;\
    end