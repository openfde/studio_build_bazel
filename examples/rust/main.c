#include <stdio.h>
#include <assert.h>
#include <stdint.h>

extern int32_t my_favorite_number();

int main(int argc, char** argv) {
    printf("My favorite number: %d\n", my_favorite_number());
    return 0;
}
