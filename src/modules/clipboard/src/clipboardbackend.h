#pragma once

#include <QByteArray>
#include <QMutex>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QThread>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>
#include <atomic>
#include <memory>
#include <vector>

struct wl_display;
struct wl_registry;
struct wl_seat;
struct ext_data_control_manager_v1;
struct ext_data_control_device_v1;
struct ext_data_control_offer_v1;
struct ext_data_control_source_v1;

struct ClipboardEntry {
    QString id;
    QString kind;
    QString text;
    QString mime;
    QString imagePath;
    QByteArray hash;
    bool pinned = false;
    qint64 timestamp = 0;
};

struct OutgoingSelection {
    QStringList mimes;
    QByteArray data;
    bool clearOnly = false;
};

class ClipboardWorker : public QThread {
    Q_OBJECT
public:
    explicit ClipboardWorker(QObject *parent = nullptr);
    ~ClipboardWorker() override;

    void stop();
    void enqueueSelection(const OutgoingSelection &sel);

    struct OfferData {
        ext_data_control_offer_v1 *offer = nullptr;
        QStringList mimes;
    };

    void handleGlobal(wl_registry *reg, uint32_t name, const char *iface, uint32_t version);
    void handleDataOffer(ext_data_control_offer_v1 *offer);
    void handleOfferMime(ext_data_control_offer_v1 *offer, const char *mime);
    void handleSelection(ext_data_control_offer_v1 *offer);
    void handlePrimarySelection(ext_data_control_offer_v1 *offer);
    void handleSourceSend(ext_data_control_source_v1 *source, const char *mime, int32_t fd);
    void handleSourceCancelled(ext_data_control_source_v1 *source);

signals:
    void availabilityChanged(bool ok);
    void selectionCaptured(const QString &kind, const QString &mime, const QByteArray &data);

protected:
    void run() override;

private:
    void applyPendingSelections();
    QByteArray receiveFromOffer(ext_data_control_offer_v1 *offer, const QString &mime);

    std::atomic<bool> m_stop{false};
    int m_wakePipe[2]{-1, -1};
    QMutex m_mutex;
    std::vector<OutgoingSelection> m_pending;

    wl_display *m_display = nullptr;
    wl_registry *m_registry = nullptr;
    wl_seat *m_seat = nullptr;
    ext_data_control_manager_v1 *m_manager = nullptr;
    ext_data_control_device_v1 *m_device = nullptr;

    std::vector<std::unique_ptr<OfferData>> m_offers;
    ext_data_control_source_v1 *m_activeSource = nullptr;
    QByteArray m_activeData;
    QByteArray m_lastSentHash;
};

class ClipboardBackend : public QObject {
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)

public:
    explicit ClipboardBackend(QObject *parent = nullptr);
    ~ClipboardBackend() override;

    bool available() const { return m_available; }
    QVariantList items() const;

    Q_INVOKABLE void copyText(const QString &text);
    Q_INVOKABLE bool copyImageFile(const QString &path);
    Q_INVOKABLE void selectItem(const QString &id);
    Q_INVOKABLE void togglePin(const QString &id);
    Q_INVOKABLE void removeItem(const QString &id);
    Q_INVOKABLE void clearUnpinned();
    Q_INVOKABLE void clearAll();

signals:
    void availableChanged();
    void itemsChanged();

private slots:
    void onAvailabilityChanged(bool ok);
    void onSelectionCaptured(const QString &kind, const QString &mime, const QByteArray &data);

private:
    void loadHistory();
    void saveHistory();
    void trimHistory();
    void addEntry(const QString &kind, const QString &mime, const QByteArray &data);
    QString cacheDir() const;
    QString historyPath() const;

    ClipboardWorker *m_worker = nullptr;
    bool m_available = false;
    std::vector<ClipboardEntry> m_entries;
    static constexpr int kMaxUnpinned = 60;
    static constexpr qint64 kMaxPayloadBytes = 16 * 1024 * 1024;
};
