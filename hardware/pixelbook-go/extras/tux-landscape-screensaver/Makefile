CC ?= gcc
CFLAGS ?= -O3 -march=native -Wall -Wextra -std=c11
LDFLAGS ?= -lm

TARGET = tux-landscape-screensaver
PREFIX ?= $(HOME)/.local

all: $(TARGET)

$(TARGET): main.c
	$(CC) $(CFLAGS) -o $(TARGET) main.c $(LDFLAGS)

install: $(TARGET)
	install -Dm755 $(TARGET) $(PREFIX)/bin/$(TARGET)

clean:
	rm -f $(TARGET)

.PHONY: all install clean
