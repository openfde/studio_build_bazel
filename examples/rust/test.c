#include <assert.h>
#include <stdint.h>

extern int32_t my_favorite_number();

int main(int argc, char** argv) {
    if (my_favorite_number() != 10) {
        // fail
        return 1;
    }
    return 0;
}

