#pragma once

#include <qbytearray.h>

namespace vast {

    class HtmlTextExtractor final {
      public:
        [[nodiscard]] static QByteArray toPlainText(const QByteArray& html);
    };

} // namespace vast
