// SPDX-License-Identifier: GPL-2.0-or-later
// VERSÃO WAYLAND (aurora-wl)
#include "windowthumbnail.h"
#include "../wl/gestor.h"

#include <QPainter>
#include <QQuickWindow>

WindowThumbnail::WindowThumbnail(QQuickItem *parent) : QQuickPaintedItem(parent) {
    m_relogio.setInterval(1000);
    connect(&m_relogio, &QTimer::timeout, this, &WindowThumbnail::capturar);
}

void WindowThumbnail::setWinId(const QVariant &w) {
    if (w == m_win) return;
    m_win = w;
    m_janela = w.isValid() ? w.toUInt() : 0;
    m_imagem = QImage();
    calcularPintada();
    Q_EMIT winIdChanged();
    update();
    atualizarRelogio();
    capturar();
}

// só pede fotografias enquanto a miniatura está à vista
void WindowThumbnail::atualizarRelogio() {
    const bool ver = m_janela && isVisible() && window() && window()->isVisible();
    if (ver && !m_relogio.isActive()) m_relogio.start();
    else if (!ver) m_relogio.stop();
}

void WindowThumbnail::itemChange(ItemChange change, const ItemChangeData &value) {
    QQuickPaintedItem::itemChange(change, value);
    if (change == ItemVisibleHasChanged || change == ItemSceneChange) {
        atualizarRelogio();
        if (isVisible()) capturar();
    }
}

void WindowThumbnail::geometryChange(const QRectF &nova, const QRectF &antiga) {
    QQuickPaintedItem::geometryChange(nova, antiga);
    calcularPintada();
}

void WindowThumbnail::capturar() {
    if (!m_janela || m_aPedir || !isVisible()) return;
    m_aPedir = true;
    const quint32 pedida = m_janela;
    Gestor::instancia()->capturar(pedida, this, [this, pedida](const QImage &img) {
        m_aPedir = false;
        if (pedida != m_janela || img.isNull()) return;
        const bool eraVazia = m_imagem.isNull();
        m_imagem = img;
        calcularPintada();
        if (eraVazia) Q_EMIT paintedSizeChanged();
        update();
    });
}

void WindowThumbnail::calcularPintada() {
    QSizeF p;
    if (!m_imagem.isNull() && width() > 0 && height() > 0)
        p = QSizeF(m_imagem.size()).scaled(QSizeF(width(), height()), Qt::KeepAspectRatio);
    if (p != m_pintada) {
        m_pintada = p;
        Q_EMIT paintedSizeChanged();
    }
}

void WindowThumbnail::paint(QPainter *p) {
    if (m_imagem.isNull() || m_pintada.isEmpty()) return;
    const QRectF alvo((width() - m_pintada.width()) / 2, (height() - m_pintada.height()) / 2,
                      m_pintada.width(), m_pintada.height());
    p->setRenderHint(QPainter::SmoothPixmapTransform);
    p->drawImage(alvo, m_imagem);
}
