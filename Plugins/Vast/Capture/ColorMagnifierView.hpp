#pragma once

#include <qcolor.h>
#include <qimage.h>
#include <qpointer.h>
#include <qqmlintegration.h>
#include <qquickitem.h>

#include "ColorPickerController.hpp"

class QSGNode;

namespace vast::capture {

    // Ownership: QML-owned QQuickItem. Observes a non-owned QPointer<CColorPickerController>
    // and renders the magnified pixel patch + crisp grid + center reticle on the Qt Quick Scene Graph.
    class CColorMagnifierView : public QQuickItem {
        Q_OBJECT
        QML_NAMED_ELEMENT(ColorMagnifierView)

        Q_PROPERTY(vast::capture::CColorPickerController* controller READ controller WRITE setController NOTIFY controllerChanged)
        Q_PROPERTY(bool active READ isActive WRITE setActive NOTIFY activeChanged)
        Q_PROPERTY(QColor gridColor READ gridColor WRITE setGridColor NOTIFY appearanceChanged)

      public:
        explicit CColorMagnifierView(QQuickItem* parent = nullptr);
        ~CColorMagnifierView() override                                             = default;
        CColorMagnifierView(const CColorMagnifierView&)                             = delete;
        CColorMagnifierView(CColorMagnifierView&&)                                  = delete;
        CColorMagnifierView&                  operator=(const CColorMagnifierView&) = delete;
        CColorMagnifierView&                  operator=(CColorMagnifierView&&)      = delete;

        [[nodiscard]] CColorPickerController* controller() const noexcept {
            return mController.data();
        }
        void               setController(CColorPickerController* controller);

        [[nodiscard]] bool isActive() const noexcept {
            return mActive;
        }
        void                 setActive(bool active);

        [[nodiscard]] QColor gridColor() const noexcept {
            return mGridColor;
        }
        void setGridColor(const QColor& color);

      Q_SIGNALS:
        void controllerChanged();
        void activeChanged();
        void appearanceChanged();

      protected:
        QSGNode* updatePaintNode(QSGNode* oldNode, UpdatePaintNodeData* data) override;
        void     geometryChange(const QRectF& newGeometry, const QRectF& oldGeometry) override;

      private:
        void                             refreshPatch();

        QPointer<CColorPickerController> mController;
        bool                             mActive    = true;
        QColor                           mGridColor = QColor(255, 255, 255, 42);
        QImage                           mPatchImage;
        bool                             mCenterIsLight = false;
        bool                             mTextureDirty  = false;
        bool                             mOverlayDirty  = true;
    };

} // namespace vast::capture
