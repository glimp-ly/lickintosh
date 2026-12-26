#pragma once

// Mainteneur : tom-jm69 (https://github.com/tom-jm69)

#include <QtCore/QMetaObject>
#include <QtCore/QPointer>
#include <QtQuick/QQuickItem>
#include <QtQml/qqmlregistration.h>
#include <atomic>
#include <mutex>
#include <thread>

class QOpenGLContext;
class QQuickWindow;
struct wl_display;
struct lickintosh_capture_scene_v1;

// Affiche la scène exportée par le plugin Hyprland lickintosh-plugin (dmabuf).
// Nécessite le backend de rendu Qt OpenGL (QSG_RHI_BACKEND=opengl, défaut sous Linux).
class CaptureScene : public QQuickItem
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString output READ output WRITE setOutput NOTIFY outputChanged)
    Q_PROPERTY(QString level READ level WRITE setLevel NOTIFY levelChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(QString error READ error NOTIFY errorChanged)
    Q_PROPERTY(int frames READ frames NOTIFY framesChanged)

public:
    explicit CaptureScene(QQuickItem *parent = nullptr);
    ~CaptureScene() override;

    QString output() const { return m_output; }
    QString level() const { return m_level; }
    bool active() const { return m_active; }
    bool available() const { return m_available; }
    QString error() const { return m_error; }
    int frames() const { return m_frames; }
    void setOutput(const QString &v);
    void setLevel(const QString &v);
    void setActive(bool v);

signals:
    void outputChanged();
    void levelChanged();
    void activeChanged();
    void availableChanged();
    void errorChanged();
    void framesChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void releaseResources() override;

private:
    struct Buf {
        int fd = -1;
        uint32_t w = 0, h = 0, stride = 0, offset = 0, format = 0, flags = 0;
        uint64_t modifier = 0;
        uint32_t gen = 0; // génération de l'annonce
        // côté rendu
        void *image = nullptr; // EGLImageKHR
        unsigned tex = 0;
        uint32_t texGen = ~0u;
    };

    void restart();
    void stop();
    void loop(QString output, QString level);
    void run(const QString &output, const QString &level);
    void freeGl(Buf &b);
    void onAfterFrameEnd();
    void updateWindowConnection(QQuickWindow *win);
    void wakeLocked();
    void setAvailable(bool v);
    void setError(const QString &e);

    QString m_output, m_level = QStringLiteral("top");
    bool m_active = true, m_available = false;
    QString m_error;
    int m_frames = 0;

    std::thread m_thread;
    std::atomic<bool> m_quit{false};
    int m_wake = -1;
    int m_retryMs = 1000;

    // état partagé (thread Wayland <-> thread de rendu)
    std::mutex m_mx;
    static constexpr int kMaxBufs = 4;
    Buf m_buf[kMaxBufs];
    uint32_t m_gen = 1;
    int m_latest = -1;                  // index du dernier frame reçu non encore consommé
    int m_current = -1;                 // index affiché
    uint32_t m_deferredReleaseMask = 0; // buffers à libérer après afterFrameEnd
    uint32_t m_releaseMask = 0;         // buffers à rendre
    bool m_resetPending = false;
    QOpenGLContext *m_glCtx = nullptr;  // context owning the imports (render thread)

    QPointer<QQuickWindow> m_connectedWindow;
    QMetaObject::Connection m_afterFrameConn;

    // callbacks Wayland (thread Wayland)
    static void onReset(void *, lickintosh_capture_scene_v1 *);
    static void onBuffer(void *, lickintosh_capture_scene_v1 *, uint32_t, int32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t);
    static void onFrame(void *, lickintosh_capture_scene_v1 *, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t);
    static void onFailed(void *, lickintosh_capture_scene_v1 *, uint32_t);
    bool m_failed = false;
    QString m_failMsg;
};
