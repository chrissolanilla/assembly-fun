.PHONY: build

default: build

build:
	as -o hello_world.o hello_world.s
	ld -o hello_world hello_world.o
	./hello_world
