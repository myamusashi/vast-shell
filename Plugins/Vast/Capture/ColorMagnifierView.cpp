#include "ColorMagnifierView.hpp"

#include <algorithm>
#include <cmath>
#include <span>

#include <qquickwindow.h>
#include <qsgflatcolormaterial.h>
#include <qsggeometry.h>
#include <qsgnode.h>
#include <qsgsimpletexturenode.h>
#include <qsgtexture.h>

namespace vast::capture {

    namespace {
        constexpr float K_MIN_GRID_CELL_PITCH = 6.0F;

        class CMagnifierRootNode final : public QSGNode {
          public:
            // Child pointers are owned by this QSGNode via appendChildNode().
            QSGSimpleTextureNode* textureNode      = nullptr;
            QSGGeometryNode*      gridNode         = nullptr;
            QSGGeometryNode*      outerReticleNode = nullptr;
            QSGGeometryNode*      innerReticleNode = nullptr;
        };

        void writeQuad(std::span<QSGGeometry::Point2D> dst, float x0, float y0, float x1, float y1) {
            dst[0].set(x0, y0);
            dst[1].set(x1, y0);
            dst[2].set(x1, y1);
            dst[3].set(x0, y0);
            dst[4].set(x1, y1);
            dst[5].set(x0, y1);
        }

        void writeRectOutlineGeometry(QSGGeometry* geometry, float left, float top, float right, float bottom, float thickness) {
            // 4 border strips = 4 quads = 24 triangle vertices
            geometry->allocate(24);
            const std::span<QSGGeometry::Point2D> pts(geometry->vertexDataAsPoint2D(), 24);
            const float                           t = std::max(1.0F, thickness);

            // Top strip
            writeQuad(pts.subspan(0, 6), left, top, right, top + t);
            // Bottom strip
            writeQuad(pts.subspan(6, 6), left, bottom - t, right, bottom);
            // Left strip (between top and bottom)
            writeQuad(pts.subspan(12, 6), left, top + t, left + t, bottom - t);
            // Right strip (between top and bottom)
            writeQuad(pts.subspan(18, 6), right - t, top + t, right, bottom - t);
        }

        QSGGeometryNode* createFlatGeometryNode(unsigned int drawingMode, const QColor& color) {
            auto* node = new QSGGeometryNode();
            auto* geom = new QSGGeometry(QSGGeometry::defaultAttributes_Point2D(), 0);
            geom->setDrawingMode(drawingMode);
            if (drawingMode == QSGGeometry::DrawLines)
                geom->setLineWidth(1.0F);
            node->setGeometry(geom);
            node->setFlag(QSGNode::OwnsGeometry, true);

            auto* mat = new QSGFlatColorMaterial();
            mat->setColor(color);
            node->setMaterial(mat);
            node->setFlag(QSGNode::OwnsMaterial, true);
            return node;
        }
    } // namespace

    CColorMagnifierView::CColorMagnifierView(QQuickItem* parent) : QQuickItem(parent) {
        setFlag(QQuickItem::ItemHasContents, true);
    }

    void CColorMagnifierView::setController(CColorPickerController* controller) {
        if (mController == controller)
            return;

        if (!mController.isNull())
            disconnect(mController.data(), nullptr, this, nullptr);

        mController = controller;
        if (!mController.isNull())
            connect(mController.data(), &CColorPickerController::sampleChanged, this, &CColorMagnifierView::refreshPatch);

        Q_EMIT controllerChanged();
        refreshPatch();
    }

    void CColorMagnifierView::setActive(bool active) {
        if (mActive == active)
            return;
        mActive = active;
        Q_EMIT activeChanged();
        if (mActive)
            refreshPatch();
        else
            update();
    }

    void CColorMagnifierView::setGridColor(const QColor& color) {
        if (mGridColor == color)
            return;
        mGridColor    = color;
        mOverlayDirty = true;
        Q_EMIT appearanceChanged();
        update();
    }

    void CColorMagnifierView::geometryChange(const QRectF& newGeometry, const QRectF& oldGeometry) {
        QQuickItem::geometryChange(newGeometry, oldGeometry);
        if (newGeometry.size() != oldGeometry.size()) {
            mOverlayDirty = true;
            update();
        }
    }

    void CColorMagnifierView::refreshPatch() {
        auto* ctrl = mController.data();
        if (!mActive || ctrl == nullptr || !ctrl->hasSample()) {
            if (!mPatchImage.isNull()) {
                mPatchImage   = QImage();
                mTextureDirty = true;
                update();
            }
            return;
        }

        mPatchImage    = ctrl->samplePatch();
        mCenterIsLight = ctrl->isLightColor();
        mTextureDirty  = true;
        mOverlayDirty  = true;
        update();
    }

    QSGNode* CColorMagnifierView::updatePaintNode(QSGNode* oldNode, UpdatePaintNodeData* /*data*/) {
        auto* root = dynamic_cast<CMagnifierRootNode*>(oldNode);
        if (!mActive || mPatchImage.isNull() || width() <= 0.0 || height() <= 0.0) {
            delete root;
            return nullptr;
        }

        if (root == nullptr) {
            root = new CMagnifierRootNode();

            root->textureNode = new QSGSimpleTextureNode();
            root->textureNode->setOwnsTexture(true);
            root->textureNode->setFiltering(QSGTexture::Nearest);
            root->appendChildNode(root->textureNode);

            root->gridNode = createFlatGeometryNode(QSGGeometry::DrawLines, mGridColor);
            root->appendChildNode(root->gridNode);

            root->outerReticleNode = createFlatGeometryNode(QSGGeometry::DrawTriangles, QColor(0, 0, 0, 220));
            root->appendChildNode(root->outerReticleNode);

            root->innerReticleNode = createFlatGeometryNode(QSGGeometry::DrawTriangles, QColor(255, 255, 255, 240));
            root->appendChildNode(root->innerReticleNode);

            mTextureDirty = true;
            mOverlayDirty = true;
        }

        const QRectF bounds = boundingRect();
        if (mTextureDirty && window() != nullptr) {
            QSGTexture* texture = window()->createTextureFromImage(mPatchImage, QQuickWindow::TextureIsOpaque);
            if (texture != nullptr) {
                root->textureNode->setTexture(texture);
                mTextureDirty = false;
            }
        }
        root->textureNode->setRect(bounds);

        if (mOverlayDirty) {
            const int   cols  = std::max(1, mPatchImage.width());
            const int   rows  = std::max(1, mPatchImage.height());
            const auto  w     = static_cast<float>(bounds.width());
            const auto  h     = static_cast<float>(bounds.height());
            const float cellW = w / static_cast<float>(cols);
            const float cellH = h / static_cast<float>(rows);

            // 1. Pixel grid lines
            auto* gridGeom = root->gridNode->geometry();
            if (auto* gridMat = dynamic_cast<QSGFlatColorMaterial*>(root->gridNode->material()); gridMat != nullptr)
                gridMat->setColor(mGridColor);
            root->gridNode->markDirty(QSGNode::DirtyMaterial);

            if (cellW >= K_MIN_GRID_CELL_PITCH && cellH >= K_MIN_GRID_CELL_PITCH && cols > 1 && rows > 1) {
                const int lineCount   = (cols - 1) + (rows - 1);
                const int vertexCount = lineCount * 2;
                gridGeom->allocate(vertexCount);
                const std::span<QSGGeometry::Point2D> pts(gridGeom->vertexDataAsPoint2D(), static_cast<size_t>(vertexCount));
                size_t                                idx = 0;
                for (int c = 1; c < cols; ++c) {
                    const float x = std::floor(static_cast<float>(c) * cellW) + 0.5F;
                    pts[idx++].set(x, 0.0F);
                    pts[idx++].set(x, h);
                }
                for (int r = 1; r < rows; ++r) {
                    const float y = std::floor(static_cast<float>(r) * cellH) + 0.5F;
                    pts[idx++].set(0.0F, y);
                    pts[idx++].set(w, y);
                }
            } else {
                gridGeom->allocate(0);
            }
            root->gridNode->markDirty(QSGNode::DirtyGeometry);

            // 2. Dual-contrast center pixel reticle
            const int    centerCol = cols / 2;
            const int    centerRow = rows / 2;
            const float  left      = std::floor(static_cast<float>(centerCol) * cellW);
            const float  top       = std::floor(static_cast<float>(centerRow) * cellH);
            const float  right     = std::ceil(static_cast<float>(centerCol + 1) * cellW);
            const float  bottom    = std::ceil(static_cast<float>(centerRow + 1) * cellH);

            const QColor outerColor = mCenterIsLight ? QColor(18, 18, 22, 235) : QColor(255, 255, 255, 240);
            const QColor innerColor = mCenterIsLight ? QColor(255, 255, 255, 235) : QColor(18, 18, 22, 230);

            writeRectOutlineGeometry(root->outerReticleNode->geometry(), left - 1.0F, top - 1.0F, right + 1.0F, bottom + 1.0F, 1.5F);
            if (auto* outerMat = dynamic_cast<QSGFlatColorMaterial*>(root->outerReticleNode->material()); outerMat != nullptr)
                outerMat->setColor(outerColor);
            root->outerReticleNode->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);

            writeRectOutlineGeometry(root->innerReticleNode->geometry(), left + 0.5F, top + 0.5F, right - 0.5F, bottom - 0.5F, 1.0F);
            if (auto* innerMat = dynamic_cast<QSGFlatColorMaterial*>(root->innerReticleNode->material()); innerMat != nullptr)
                innerMat->setColor(innerColor);
            root->innerReticleNode->markDirty(QSGNode::DirtyGeometry | QSGNode::DirtyMaterial);

            mOverlayDirty = false;
        }

        return root;
    }

} // namespace vast::capture
