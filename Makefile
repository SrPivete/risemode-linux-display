# rise-mode-lcd — build the daemon from src/
CC      ?= cc
CFLAGS  ?= -std=c11 -O2 -Wall -Wextra -Werror -fstack-protector-strong -D_FORTIFY_SOURCE=2
SRC     := $(wildcard src/*.c)
HDR     := $(wildcard src/*.h)
OBJ     := $(SRC:.c=.o)

rise-mode-lcd: $(OBJ)
	$(CC) $(CFLAGS) -o $@ $(OBJ)

src/%.o: src/%.c $(HDR)
	$(CC) $(CFLAGS) -c $< -o $@

clean:
	rm -f src/*.o rise-mode-lcd

.PHONY: clean
