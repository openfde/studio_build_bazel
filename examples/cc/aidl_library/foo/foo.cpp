#include <aidl/A1/BpFoo.h>

namespace android {
    void main() {
        // Call boilerplate implementation of proxy (e.g. BpBar)
        aidl::A1::BpFoo* bb = new aidl::A1::BpFoo(nullptr);
        bb->doFoo();
    };
}
