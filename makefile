# -- Get path for ca65 and ld65
ifeq ($(OS), Windows_NT)
	CC65_HOME = ..\Tools\cc65
	AS = $(CC65_HOME)\bin\ca65.exe
	LD = $(CC65_HOME)\bin\ld65.exe
	EMU = ../Tools/Mesen_2.1.1/Mesen.exe
else
	UNAME_S := $(shell uname -s)
	ifeq ($(UNAME_S), Linux)
		CC65_HOME = ../Tools/cc65-linux
		AS = $(CC65_HOME)/bin/ca65
		LD = $(CC65_HOME)/bin/ld65
		# Utilise mesen2 installé depuis l'AUR (build from source = fix du crash std::bad_cast)
		# Fallback sur le binaire local si mesen2 n'est pas dans le PATH
		EMU := $(shell command -v mesen2 2>/dev/null || command -v Mesen 2>/dev/null || echo ../Tools/Mesen/Mesen)
	endif
		
endif
# Nom du projet (sans extension)
PROJECT = rainfall

# Chemins
SRC_DIR = ./src
OBJ_DIR = ./obj
BIN_DIR = ./bin

# Fichiers sources 
ASM_SOURCES = $(SRC_DIR)/$(PROJECT).asm

# Fichiers objets
ASM_OBJECTS = $(patsubst $(SRC_DIR)/%.asm,$(OBJ_DIR)/%.o,$(ASM_SOURCES))
OBJECTS     = $(ASM_OBJECTS)

# Fichier final (version EN par défaut)
TARGET = $(BIN_DIR)/$(PROJECT).nes
# Version JP
TARGET_JP = $(BIN_DIR)/$(PROJECT)_jp.nes

# Outils
RM = rm -f

# Flags
ASFLAGS = -g --cpu 6502 --verbose
LDFLAGS = -C $(SRC_DIR)/$(PROJECT).cfg -o $(TARGET) --dbgfile $(BIN_DIR)/$(PROJECT).dbg -m $(BIN_DIR)/$(PROJECT).map.txt -Ln $(BIN_DIR)/$(PROJECT).labels.txt
LDFLAGS_JP = -C $(SRC_DIR)/$(PROJECT).cfg -o $(TARGET_JP) --dbgfile $(BIN_DIR)/$(PROJECT)_jp.dbg -m $(BIN_DIR)/$(PROJECT)_jp.map.txt -Ln $(BIN_DIR)/$(PROJECT)_jp.labels.txt


# Règles
all: $(TARGET)

jp: $(TARGET_JP)

debug:
	echo $(TARGET)
	echo $(OBJECTS)

$(OBJ_DIR)/%.o: $(SRC_DIR)/%.asm
	@mkdir -p $(@D)
	$(AS) $(ASFLAGS) $< -o $@

$(TARGET): $(OBJECTS)
	@mkdir -p $(@D)
	$(LD) $(LDFLAGS) $(OBJECTS)

$(TARGET_JP): $(OBJ_DIR)/$(PROJECT)_jp.o
	@mkdir -p $(@D)
	$(LD) $(LDFLAGS_JP) $(OBJ_DIR)/$(PROJECT)_jp.o

clean:
	$(RM) $(OBJ_DIR)/*.o
	$(RM) $(BIN_DIR)/*.nes
	$(RM) $(BIN_DIR)/*.dbg
	$(RM) $(BIN_DIR)/*.map.txt
	$(RM) $(BIN_DIR)/*.labels.txt

run:
	$(EMU) $(TARGET)

run-jp:
	$(EMU) $(TARGET_JP)

.PHONY: all clean jp run run-jp
	
