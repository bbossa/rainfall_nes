# ROM expérimentale parallaxe (branche exp/parallax)
CC65_HOME = ../../Tools/cc65-linux
AS = $(CC65_HOME)/bin/ca65
LD = $(CC65_HOME)/bin/ld65

SRC = src/rainfall_exp.asm
OBJ = rainfall_exp.o
TARGET = bin/rainfall_exp.nes

all: $(TARGET)

$(TARGET): $(SRC) src/rainfall.chr
	$(AS) -g --cpu 6502 $(SRC) -o $(OBJ)
	$(LD) -C src/rainfall.cfg -o $(TARGET) $(OBJ)

clean:
	rm -f $(OBJ) $(TARGET)

.PHONY: all clean
