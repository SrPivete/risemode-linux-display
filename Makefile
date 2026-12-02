# rise-mode-lcd — build the daemon from src/
CC      ?= cc
CFLAGS  ?= -std=c11 -O2 -Wall -Wextra -Werror -fstack-protector-strong -D_FORTIFY_SOURCE=2
SRC     := $(wildcard src/*.c)
HDR     := $(wildcard src/*.h)
OBJ     := $(SRC:.c=.o)
TEST_BIN := tests/test_core

rise-mode-lcd: $(OBJ)
	$(CC) $(CFLAGS) -o $@ $(OBJ)

src/%.o: src/%.c $(HDR)
	$(CC) $(CFLAGS) -c $< -o $@

$(TEST_BIN): tests/test_core.c src/display.c src/util.c src/hid.c src/sensors.c $(HDR)
	$(CC) $(CFLAGS) -Isrc -o $@ tests/test_core.c src/display.c src/util.c src/hid.c src/sensors.c

test: $(TEST_BIN)
	./$(TEST_BIN)

clean:
	rm -f src/*.o rise-mode-lcd $(TEST_BIN)

.PHONY: clean test
