#include <A1/BpFoo.h>

int main() { 
    // Call boilerplate implementation of proxy (e.g. BpBar)
    A1::BpFoo* bb = new A1::BpFoo(nullptr);
    bb->doFoo();
    return 0;
}
