#include <A1/BpFoo.h>

namespace android {
    void main() {
        // Call boilerplate implementation of proxy (e.g. BpBar)
        A1::BpFoo* bb = new A1::BpFoo(nullptr);
        bb->doFoo();
    };
}
