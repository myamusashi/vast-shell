#pragma once

#include <cstddef>
#include <cstring>
#include <string>
#include <strings.h>

#include <qbytearray.h>
#include <qstring.h>

namespace vast::pinentry {

    inline void cleanseMemory(void* pointer, std::size_t byteCount) noexcept {
        if (pointer != nullptr && byteCount > 0)
            ::explicit_bzero(pointer, byteCount);
    }

    inline void cleanseByteArray(QByteArray& buffer) noexcept {
        if (buffer.isEmpty())
            return;
        cleanseMemory(buffer.data(), static_cast<std::size_t>(buffer.size()));
        buffer.clear();
    }

    inline void cleanseString(std::string& text) noexcept {
        if (text.empty())
            return;
        cleanseMemory(text.data(), text.size());
        text.clear();
    }

    inline void cleanseQString(QString& text) noexcept {
        if (text.isEmpty())
            return;
        cleanseMemory(text.data(), static_cast<std::size_t>(text.size()) * sizeof(QChar));
        text.clear();
    }

    class CScopedByteArrayWipe {
      public:
        explicit CScopedByteArrayWipe(QByteArray& buffer) noexcept : mBuffer(buffer) {}
        ~CScopedByteArrayWipe() {
            cleanseByteArray(mBuffer);
        }

        CScopedByteArrayWipe(const CScopedByteArrayWipe&)            = delete;
        CScopedByteArrayWipe& operator=(const CScopedByteArrayWipe&) = delete;
        CScopedByteArrayWipe(CScopedByteArrayWipe&&)                 = delete;
        CScopedByteArrayWipe& operator=(CScopedByteArrayWipe&&)      = delete;

      private:
        QByteArray& mBuffer;
    };

} // namespace vast::pinentry
