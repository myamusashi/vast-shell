#pragma once

#include <qdbusabstractadaptor.h>
#include <qobject.h>
#include <qstring.h>
#include <qvariant.h>

namespace vast {

    class CSharePickerManager;

    class CSharePickerAdaptor : public QDBusAbstractAdaptor {
        Q_OBJECT
        Q_CLASSINFO("D-Bus Interface", "org.vast.Shell.SharePicker")

      public:
        explicit CSharePickerAdaptor(CSharePickerManager* manager);
        ~CSharePickerAdaptor() override = default;

        CSharePickerAdaptor(const CSharePickerAdaptor&)            = delete;
        CSharePickerAdaptor& operator=(const CSharePickerAdaptor&) = delete;
        CSharePickerAdaptor(CSharePickerAdaptor&&)                 = delete;
        CSharePickerAdaptor& operator=(CSharePickerAdaptor&&)      = delete;

      public Q_SLOTS:
        // D-Bus method names are exported literally from QDBusAbstractAdaptor slots.
        // NOLINTBEGIN(readability-identifier-naming)
        QString Pick(const QVariantMap& request);
        void    Cancel();
        // NOLINTEND(readability-identifier-naming)

      private:
        CSharePickerManager* mManager{nullptr};
    };

} // namespace vast
