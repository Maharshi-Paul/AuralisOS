# ==============================================================================
# AuralisOS System Dashboard Makefile (Standalone Native Build)
# ==============================================================================

CC ?= gcc
CFLAGS ?= -O2 -Wall -Wextra -D_GNU_SOURCE
CPPFLAGS += -I../common
PREFIX ?= /usr/local

PKGS := gtk4
PKG_CFLAGS := $(shell pkg-config --cflags $(PKGS) 2>/dev/null)
PKG_LIBS   := $(shell pkg-config --libs $(PKGS) 2>/dev/null) -lm

TARGET := auralis-dashboard
SRC := main.c ../common/auralis-sysinfo.c

.PHONY: all clean install

all: $(TARGET)

$(TARGET): $(SRC) ../common/auralis-sysinfo.h
	$(CC) $(CPPFLAGS) $(CFLAGS) $(PKG_CFLAGS) -o $@ $(SRC) $(PKG_LIBS)

install: $(TARGET)
	install -d $(DESTDIR)$(PREFIX)/bin
	install -m 755 $(TARGET) $(DESTDIR)$(PREFIX)/bin/
	install -d $(DESTDIR)/usr/share/auralis-dashboard
	install -m 644 style.css $(DESTDIR)/usr/share/auralis-dashboard/

clean:
	rm -f $(TARGET) *.o
