#include <climits>
#include <cstddef>
#include <cstdio>
#include <cstdlib>
#include <cstring>

namespace {

    // Kept out-of-line so UBSan's static object-size check cannot see the
    // allocation size and ASan's heap redzone check fires directly.
    [[gnu::noinline]] int readAt(const volatile int* ptr, std::size_t index) {
        return ptr[index];
    }

    // Deliberately triggers a dynamic heap-buffer-overflow so ASan catches it.
    [[gnu::noinline]] int triggerAsan(std::size_t count) {
        auto*     buf = new int[count]();
        const int val = readAt(buf, count);
        delete[] buf;
        return val;
    }

    // Deliberately triggers signed integer overflow to verify UBSan is active
    // even under NixOS hardening flags.
    int triggerUbsan(int base) {
        const volatile int a = base;
        const volatile int b = 1;
        return a + b;
    }

    [[gnu::noinline]] int touchFirst(volatile int* ptr) {
        ptr[0] = 42;
        return ptr[0];
    }

    // Deliberately leaks an unreachable heap allocation so LSan catches it.
    // Escaping through a noinline helper prevents Clang -O1 heap elision.
    [[gnu::noinline]] int triggerLsan(std::size_t count) {
        auto*     leaked = new int[count]();
        const int result = touchFirst(leaked);
        return result;
    }

} // namespace

int main(int argc, char** argv) {
    if (argc < 2)
        return 0;

    const char* mode = argv[1];
    if (std::strcmp(mode, "asan") == 0) {
        const std::size_t count = argc > 2 ? static_cast<std::size_t>(std::strtoull(argv[2], nullptr, 10)) : 4U;
        std::printf("%d\n", triggerAsan(count));
        return 0;
    }

    if (std::strcmp(mode, "ubsan") == 0) {
        const int base = argc > 2 ? std::atoi(argv[2]) : INT_MAX;
        std::printf("%d\n", triggerUbsan(base));
        return 0;
    }

    if (std::strcmp(mode, "lsan") == 0) {
        const std::size_t count = argc > 2 ? static_cast<std::size_t>(std::strtoull(argv[2], nullptr, 10)) : 64U;
        std::printf("%d\n", triggerLsan(count));
        return 0;
    }

    return 2;
}
